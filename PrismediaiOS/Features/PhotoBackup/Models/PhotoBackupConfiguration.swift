import Foundation

/// Backup choices for this device. Having one means backup is on.
struct PhotoBackupConfiguration: Codable, Equatable, Sendable {
    var destination: PhotoBackupDestination
    var includesVideos = true
    /// Whether the short video behind each Live Photo is kept as its own file.
    var includesLivePhotoVideos = false
    var allowsCellular = false
}
