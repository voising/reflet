import AVFoundation
import AppKit
import SwiftUI

/// Shows the frame captured `delay` seconds ago, flipped like a mirror and filling the view.
/// Live is simply a delay of zero, so switching never changes the picture's look.
final class MirrorView: NSView {
    private let store: FrameStore
    private let model: MirrorModel
    private let videoLayer = AVSampleBufferDisplayLayer()
    private var link: CADisplayLink?
    private var shownTime: Double?

    init(store: FrameStore, model: MirrorModel) {
        self.store = store
        self.model = model
        super.init(frame: .zero)
        wantsLayer = true
        layer?.backgroundColor = .black
        videoLayer.videoGravity = .resizeAspectFill
        videoLayer.setAffineTransform(CGAffineTransform(scaleX: -1, y: 1))
        layer?.addSublayer(videoLayer)

        let overlay = NSHostingView(rootView: OverlayView(model: model))
        overlay.sizingOptions = []
        overlay.frame = bounds
        overlay.autoresizingMask = [.width, .height]
        addSubview(overlay)

        addTrackingArea(NSTrackingArea(rect: .zero,
                                       options: [.mouseMoved, .activeInKeyWindow, .inVisibleRect],
                                       owner: self))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        // Not `frame`, which is undefined on a transformed layer.
        videoLayer.bounds = CGRect(origin: .zero, size: bounds.size)
        videoLayer.position = CGPoint(x: bounds.midX, y: bounds.midY)
        CATransaction.commit()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        link?.invalidate()
        link = nil
        guard window != nil else { return }
        link = displayLink(target: self, selector: #selector(tick))
        link?.add(to: .main, forMode: .common)
    }

    override func mouseMoved(with event: NSEvent) {
        model.wake()
    }

    @objc private func tick(_ link: CADisplayLink) {
        refresh()
    }

    func refresh() {
        var waiting: Int?
        switch store.lookup(FrameStore.now - Double(model.delay)) {
        case let .frame(buffer, time):
            if time != shownTime, show(buffer) { shownTime = time }
        case let .waiting(seconds):
            // Keep the current picture. At delay 0 this is only sub-frame clock jitter.
            if model.delay > 0 { waiting = Int(seconds.rounded(.up)) }
        case .empty:
            break
        }
        if model.waiting != waiting { model.waiting = waiting }
    }

    private func show(_ buffer: CVPixelBuffer) -> Bool {
        let renderer = videoLayer.sampleBufferRenderer
        if renderer.status == .failed || renderer.requiresFlushToResumeDecoding { renderer.flush() }
        guard renderer.isReadyForMoreMediaData, let sample = Self.sample(buffer) else { return false }
        renderer.enqueue(sample)
        return true
    }

    private static func sample(_ buffer: CVPixelBuffer) -> CMSampleBuffer? {
        var format: CMVideoFormatDescription?
        CMVideoFormatDescriptionCreateForImageBuffer(allocator: nil, imageBuffer: buffer,
                                                     formatDescriptionOut: &format)
        guard let format else { return nil }
        // Stamped now, not at capture: going back in time must still look like new frames.
        var timing = CMSampleTimingInfo(duration: .invalid,
                                        presentationTimeStamp: CMClockGetTime(CMClockGetHostTimeClock()),
                                        decodeTimeStamp: .invalid)
        var sample: CMSampleBuffer?
        CMSampleBufferCreateReadyWithImageBuffer(allocator: nil, imageBuffer: buffer,
                                                 formatDescription: format, sampleTiming: &timing,
                                                 sampleBufferOut: &sample)
        guard let sample else { return nil }
        if let attachments = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: true)
            as? [NSMutableDictionary] {
            attachments.first?[kCMSampleAttachmentKey_DisplayImmediately] = true
        }
        return sample
    }
}
