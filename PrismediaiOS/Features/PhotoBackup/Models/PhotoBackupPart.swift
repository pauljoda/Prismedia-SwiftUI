import Foundation

/// A separately stored piece of a photo library item.
enum PhotoBackupPart: String, Codable, CaseIterable, Sendable {
    /// The untouched capture, including a RAW file taken with it.
    case original
    /// The video behind a Live Photo.
    case liveVideo
    /// The item as it currently looks after being edited.
    case edit
}
