import Foundation

/// One item of the device's photo library.
struct PhotoBackupAsset: Equatable, Identifiable, Sendable {
    let id: String
    let modifiedAt: Date?
    let isVideo: Bool
    let isLivePhoto: Bool
    let isEdited: Bool
}
