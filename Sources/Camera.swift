import AVFoundation
import os

/// Owns the capture session and feeds frames to the store. Session work stays on `sessionQueue`.
final class Camera: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    enum Status: Sendable {
        case starting, running, denied, noCamera
    }

    private static let preferredKey = "cameraID"

    private let store: FrameStore
    private let onStatus: @MainActor @Sendable (Status) -> Void
    private let session = AVCaptureSession()
    private let output = AVCaptureVideoDataOutput()
    private let sessionQueue = DispatchQueue(label: "reflet.session")
    private let captureQueue = DispatchQueue(label: "reflet.capture", qos: .userInteractive)
    private let log = Logger(subsystem: "local.reflet.app", category: "camera")
    private var current: AVCaptureDevice?

    init(store: FrameStore, onStatus: @escaping @MainActor @Sendable (Status) -> Void) {
        self.store = store
        self.onStatus = onStatus
        super.init()
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(devicesChanged),
                           name: AVCaptureDevice.wasConnectedNotification, object: nil)
        center.addObserver(self, selector: #selector(devicesChanged),
                           name: AVCaptureDevice.wasDisconnectedNotification, object: nil)
        center.addObserver(self, selector: #selector(sessionFailed),
                           name: AVCaptureSession.runtimeErrorNotification, object: session)
    }

    // MARK: Choosing a camera

    static func devices() -> [AVCaptureDevice] {
        AVCaptureDevice.DiscoverySession(
            deviceTypes: [.builtInWideAngleCamera, .external, .continuityCamera],
            mediaType: .video, position: .unspecified).devices
    }

    /// The user's pick if it's connected, otherwise the built-in camera. Never an iPhone by surprise.
    static func selectedDevice() -> AVCaptureDevice? {
        let all = devices()
        let preferred = UserDefaults.standard.string(forKey: preferredKey)
        return all.first { $0.uniqueID == preferred }
            ?? all.first { $0.deviceType == .builtInWideAngleCamera }
            ?? all.first { $0.deviceType == .external }
            ?? all.first
    }

    func select(id: String) {
        UserDefaults.standard.set(id, forKey: Self.preferredKey)
        refresh()
    }

    // MARK: Session

    func start() {
        Task {
            if await AVCaptureDevice.requestAccess(for: .video) {
                refresh()
            } else {
                await onStatus(.denied)
            }
        }
    }

    private func refresh() {
        guard AVCaptureDevice.authorizationStatus(for: .video) == .authorized else { return }
        sessionQueue.async { self.configure() }
    }

    private func configure() {
        guard let device = Self.selectedDevice() else {
            session.stopRunning()
            current = nil
            return report(.noCamera)
        }
        if device.uniqueID != current?.uniqueID {
            do {
                try use(device)
            } catch {
                log.error("Can't use camera: \(error.localizedDescription)")
                current = nil
                return report(.noCamera)
            }
        }
        if !session.isRunning { session.startRunning() }
        report(session.isRunning ? .running : .noCamera)
    }

    private func use(_ device: AVCaptureDevice) throws {
        let input = try AVCaptureDeviceInput(device: device)
        session.beginConfiguration()
        defer { session.commitConfiguration() }

        session.inputs.forEach(session.removeInput)
        // The previous preset may not suit the new camera; .high fits every one.
        session.sessionPreset = .high
        guard session.canAddInput(input) else { throw AVError(.deviceNotConnected) }
        session.addInput(input)
        if session.canSetSessionPreset(.hd1920x1080) { session.sessionPreset = .hd1920x1080 }

        if session.outputs.isEmpty {
            // 4:2:0 takes well under half the memory of BGRA.
            output.videoSettings = [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
            ]
            output.alwaysDiscardsLateVideoFrames = true
            output.setSampleBufferDelegate(self, queue: captureQueue)
            guard session.canAddOutput(output) else { throw AVError(.unknown) }
            session.addOutput(output)
        }
        // MirrorView does the flip, so make sure the camera never flips too.
        if let connection = output.connection(with: .video), connection.isVideoMirroringSupported {
            connection.automaticallyAdjustsVideoMirroring = false
            connection.isVideoMirrored = false
        }
        current = device
        store.removeAll()
    }

    private func report(_ status: Status) {
        let onStatus = onStatus
        Task { @MainActor in onStatus(status) }
    }

    @objc private func devicesChanged(_ note: Notification) { refresh() }

    @objc private func sessionFailed(_ note: Notification) {
        let error = note.userInfo?[AVCaptureSessionErrorKey] as? Error
        log.error("Session error: \(error?.localizedDescription ?? "unknown")")
        sessionQueue.asyncAfter(deadline: .now() + 1) { self.configure() }
    }

    // MARK: Frames

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        guard let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let now = FrameStore.now
        var time = now
        if let clock = session.synchronizationClock {
            let converted = CMSyncConvertTime(CMSampleBufferGetPresentationTimeStamp(sampleBuffer),
                                              from: clock, to: CMClockGetHostTimeClock()).seconds
            // Some virtual cameras report nonsense timestamps.
            if abs(converted - now) < 1 { time = converted }
        }
        store.push(buffer, at: time)
    }

    func captureOutput(_ output: AVCaptureOutput, didDrop sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        let reason = CMGetAttachment(sampleBuffer, key: kCMSampleBufferAttachmentKey_DroppedFrameReason,
                                     attachmentModeOut: nil)
        log.warning("Dropped frame: \(String(describing: reason))")
    }
}
