import XCTest

final class DelayLineTests: XCTestCase {
    /// One frame per second, each holding its own timestamp.
    private func line(_ times: ClosedRange<Int>) -> DelayLine<Int> {
        var line = DelayLine<Int>()
        for time in times { line.append(time, at: Double(time)) }
        return line
    }

    private func frame(_ line: DelayLine<Int>, _ target: Double) -> Int? {
        if case let .frame(frame, _) = line.lookup(target) { return frame }
        return nil
    }

    func testEmpty() {
        guard case .empty = DelayLine<Int>().lookup(5) else { return XCTFail() }
    }

    func testPicksNewestFrameAtOrBeforeTarget() {
        let line = line(0...10)
        XCTAssertEqual(frame(line, 4), 4)
        XCTAssertEqual(frame(line, 4.9), 4)
        XCTAssertEqual(frame(line, 0), 0)
        XCTAssertEqual(frame(line, 99), 10)
    }

    func testWaitsWhenHistoryIsTooShort() {
        guard case let .waiting(seconds) = line(10...12).lookup(7) else { return XCTFail() }
        XCTAssertEqual(seconds, 3)
    }

    func testTrimKeepsTheFrameShownAtTheCutoff() {
        var line = line(0...10)
        line.trim(before: 4.5)
        XCTAssertEqual(line.count, 7)
        XCTAssertEqual(frame(line, 4.5), 4)
        XCTAssertNil(frame(line, 3.9))
    }

    func testTrimBeforeAnyFrameKeepsEverything() {
        var line = line(5...8)
        line.trim(before: 1)
        XCTAssertEqual(line.count, 4)
    }

    func testIgnoresFramesThatGoBackInTime() {
        var line = line(0...3)
        line.append(99, at: 2)
        line.append(99, at: 3)
        XCTAssertEqual(line.count, 4)
        XCTAssertEqual(frame(line, 5), 3)
    }
}
