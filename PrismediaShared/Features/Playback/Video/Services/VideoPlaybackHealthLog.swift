import AVFoundation
import OSLog

/// Records dropped frames and stalls that AVPlayer recovers from without an error, so an
/// intermittent stutter can be traced from the device log. Never logs stream URLs.
@MainActor
final class VideoPlaybackHealthLog {
    private static let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "Prismedia",
        category: "VideoPlayback"
    )
    private static let interval: TimeInterval = 10

    private weak var item: AVPlayerItem?
    private var nextCheck: TimeInterval = 0
    private var droppedFrames = 0
    private var stalls = 0

    func observe(_ current: AVPlayerItem?) {
        let now = ProcessInfo.processInfo.systemUptime
        if item !== current {
            item = current
            droppedFrames = 0
            stalls = 0
            nextCheck = 0
        }
        guard now >= nextCheck, let current else { return }
        nextCheck = now + Self.interval
        guard let events = current.accessLog()?.events, let latest = events.last else { return }

        // AVFoundation reports a negative count when a value is unknown.
        let dropped = events.reduce(0) { $0 + max(0, $1.numberOfDroppedVideoFrames) }
        let stalled = events.reduce(0) { $0 + max(0, $1.numberOfStalls) }
        if dropped > droppedFrames || stalled > stalls {
            let position = current.currentTime()
            let buffered = current.loadedTimeRanges.map(\.timeRangeValue)
                .first { $0.containsTime(position) }
                .map { ($0.end - position).seconds } ?? 0
            Self.logger.notice(
                "At \(position.seconds, format: .fixed(precision: 1))s: \(dropped - self.droppedFrames) dropped frames, \(stalled - self.stalls) stalls, \(buffered, format: .fixed(precision: 1))s buffered, \(latest.observedBitrate / 1_000_000, format: .fixed(precision: 1)) Mb/s observed"
            )
        }
        droppedFrames = dropped
        stalls = stalled
    }
}
