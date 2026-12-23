import XCTest

@testable import PrismediaCore

final class VideoRefreshScheduleTests: XCTestCase {
    private let film = 1001.0 / 24000

    /// Frames due right on a refresh, a little early or late each time, still get one refresh each.
    func testFramesDueOnARefreshKeepAnEvenCadence() {
        var schedule = VideoRefreshSchedule()
        schedule.setRefresh(time: 100, interval: film)
        let slots = (0..<240).map { index in
            let jitter = index.isMultiple(of: 2) ? 0.003 : -0.003
            let due = 100 + (Double(index) + 0.5) * film + jitter
            return (schedule.time(for: due) - 100) / film
        }

        for (slot, next) in zip(slots, slots.dropFirst()) { XCTAssertEqual(next - slot, 1, accuracy: 0.001) }
        // Always midway between two refreshes, and never far from when the frame is due.
        XCTAssertEqual(slots[0] - slots[0].rounded(.down), 0.5, accuracy: 0.001)
    }

    func testDriftingClocksStayWithinARefreshOfTheVideo() {
        var schedule = VideoRefreshSchedule()
        let interval = 1.0 / 24
        for index in 0..<24000 {
            if index.isMultiple(of: 12) {
                schedule.setRefresh(time: (Double(index) * film / interval).rounded() * interval, interval: interval)
            }
            let due = Double(index) * film
            XCTAssertLessThan(abs(schedule.time(for: due) - due), interval * 1.5)
        }
    }

    func testFramesPassThroughUntilTheScreenIsKnown() {
        var schedule = VideoRefreshSchedule()
        XCTAssertEqual(schedule.time(for: 12.34), 12.34)
    }
}
