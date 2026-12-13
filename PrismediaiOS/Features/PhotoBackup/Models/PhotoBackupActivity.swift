import Foundation

/// What the backup is doing now.
enum PhotoBackupActivity: Equatable, Sendable {
    case idle
    case running
    case stopped(PhotoBackupStopReason)
}
