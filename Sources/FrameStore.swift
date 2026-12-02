import CoreMedia
import CoreVideo
import Foundation

/// Thread-safe frame history: written by the capture queue, read by the display link.
final class FrameStore: @unchecked Sendable {
    /// Always kept, so any delay up to this long applies instantly.
    static let minimumHistory = 10.0

    static var now: Double { CMClockGetTime(CMClockGetHostTimeClock()).seconds }

    private let lock = NSLock()
    private var line = DelayLine<CVPixelBuffer>()
    private var history = FrameStore.minimumHistory

    // Only touched by the capture queue.
    private var pool: CVPixelBufferPool?
    private var poolKey: [Int] = []

    var count: Int { lock.withLock { line.count } }

    func setDelay(_ delay: Double) {
        lock.withLock { history = max(delay, Self.minimumHistory) }
    }

    func lookup(_ target: Double) -> DelayLine<CVPixelBuffer>.Lookup {
        lock.lock()
        defer { lock.unlock() }
        return line.lookup(target)
    }

    func removeAll() {
        lock.withLock { line.removeAll() }
    }

    /// Stores a copy. Keeping the camera's own buffer would drain its small pool and stall capture.
    func push(_ source: CVPixelBuffer, at time: Double) {
        guard let copy = copy(source) else { return }
        lock.lock()
        defer { lock.unlock() }
        line.append(copy, at: time)
        line.trim(before: Self.now - history)
    }

    private func copy(_ source: CVPixelBuffer) -> CVPixelBuffer? {
        guard let pool = pool(matching: source) else { return nil }
        var output: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, pool, &output)
        guard let target = output else { return nil }

        guard CVPixelBufferLockBaseAddress(source, .readOnly) == kCVReturnSuccess else { return nil }
        defer { CVPixelBufferUnlockBaseAddress(source, .readOnly) }
        guard CVPixelBufferLockBaseAddress(target, []) == kCVReturnSuccess else { return nil }
        defer { CVPixelBufferUnlockBaseAddress(target, []) }

        for plane in 0..<CVPixelBufferGetPlaneCount(source) {
            guard let from = CVPixelBufferGetBaseAddressOfPlane(source, plane),
                  let to = CVPixelBufferGetBaseAddressOfPlane(target, plane) else { return nil }
            let fromStride = CVPixelBufferGetBytesPerRowOfPlane(source, plane)
            let toStride = CVPixelBufferGetBytesPerRowOfPlane(target, plane)
            let rows = CVPixelBufferGetHeightOfPlane(source, plane)
            if fromStride == toStride {
                memcpy(to, from, fromStride * rows)
            } else {
                for row in 0..<rows {
                    memcpy(to + row * toStride, from + row * fromStride, min(fromStride, toStride))
                }
            }
        }
        CVBufferPropagateAttachments(source, target)
        return target
    }

    private func pool(matching buffer: CVPixelBuffer) -> CVPixelBufferPool? {
        let width = CVPixelBufferGetWidth(buffer)
        let height = CVPixelBufferGetHeight(buffer)
        let format = CVPixelBufferGetPixelFormatType(buffer)
        let key = [width, height, Int(format)]
        if key == poolKey, let pool { return pool }

        let attributes: [CFString: Any] = [
            kCVPixelBufferWidthKey: width,
            kCVPixelBufferHeightKey: height,
            kCVPixelBufferPixelFormatTypeKey: format,
            kCVPixelBufferIOSurfacePropertiesKey: [:] as [String: Any],
        ]
        pool = nil
        CVPixelBufferPoolCreate(nil, nil, attributes as CFDictionary, &pool)
        poolKey = key
        return pool
    }
}
