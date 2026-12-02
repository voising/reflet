import AppKit
import Observation

@MainActor @Observable
final class MirrorModel {
    static let maxDelay = 30

    private(set) var delay = 0
    private(set) var isAwake = false
    /// Whole seconds until the requested delay is available, while the picture is held.
    var waiting: Int?
    var status = Camera.Status.starting
    var isHovering = false {
        didSet { if !isHovering { wake() } }
    }

    var showsControl: Bool { isAwake || isHovering || waiting != nil }

    @ObservationIgnored var onDelayChange: (Int) -> Void = { _ in }
    @ObservationIgnored var onSleep: () -> Void = {}
    @ObservationIgnored private var sleepTask: Task<Void, Never>?
    @ObservationIgnored private var lastDelay: Int {
        get { max(1, min(Self.maxDelay, UserDefaults.standard.object(forKey: "lastDelay") as? Int ?? 5)) }
        set { UserDefaults.standard.set(newValue, forKey: "lastDelay") }
    }

    func setDelay(_ seconds: Int) {
        delay = max(0, min(Self.maxDelay, seconds))
        if delay > 0 { lastDelay = delay }
        onDelayChange(delay)
        wake()
    }

    func toggleLive() {
        setDelay(delay == 0 ? lastDelay : 0)
    }

    /// Shows the control, then lets it fade again.
    func wake() {
        if !isAwake { isAwake = true }
        sleepTask?.cancel()
        sleepTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2.5))
            guard !Task.isCancelled, let self else { return }
            isAwake = false
            if !isHovering { onSleep() }
        }
    }
}
