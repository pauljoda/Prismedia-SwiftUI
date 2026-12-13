import Foundation

/// How much of the photo library is on the server.
struct PhotoBackupProgress: Equatable, Sendable {
    var backedUp = 0
    var total = 0
    /// Items skipped in this run. They stay pending and are tried again next time.
    var failed = 0
    /// Share of the current file already sent, so one long video still shows movement.
    var currentFileFraction = 0.0

    var remaining: Int { max(0, total - backedUp) }

    var fractionCompleted: Double {
        total == 0 ? 0 : min(1, (Double(backedUp + failed) + currentFileFraction) / Double(total))
    }
}
