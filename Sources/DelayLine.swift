/// Time-ordered frames, looked up by the moment they were captured.
struct DelayLine<Frame> {
    enum Lookup {
        case frame(Frame, time: Double)
        /// Nothing that old has been recorded; it will be in this many seconds.
        case waiting(Double)
        case empty
    }

    private var entries: [(time: Double, frame: Frame)] = []

    var count: Int { entries.count }

    /// Frames that aren't newer than the last one are ignored.
    mutating func append(_ frame: Frame, at time: Double) {
        if let last = entries.last, time <= last.time { return }
        entries.append((time, frame))
    }

    /// The newest frame captured at or before `target`.
    func lookup(_ target: Double) -> Lookup {
        guard let first = entries.first else { return .empty }
        guard let index = lastIndex(atOrBefore: target) else { return .waiting(first.time - target) }
        return .frame(entries[index].frame, time: entries[index].time)
    }

    /// Drops frames no longer needed to show any moment from `cutoff` onwards.
    mutating func trim(before cutoff: Double) {
        guard let index = lastIndex(atOrBefore: cutoff), index > 0 else { return }
        entries.removeFirst(index)
    }

    mutating func removeAll() {
        entries.removeAll()
    }

    private func lastIndex(atOrBefore target: Double) -> Int? {
        var low = 0
        var high = entries.count
        while low < high {
            let mid = (low + high) / 2
            if entries[mid].time <= target { low = mid + 1 } else { high = mid }
        }
        return low == 0 ? nil : low - 1
    }
}
