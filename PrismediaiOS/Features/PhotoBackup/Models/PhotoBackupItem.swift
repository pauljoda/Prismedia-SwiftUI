import Foundation

/// A photo library item with the parts the server does not have yet.
struct PhotoBackupItem: Equatable, Sendable {
    let asset: PhotoBackupAsset
    let parts: [PhotoBackupPart]
}
