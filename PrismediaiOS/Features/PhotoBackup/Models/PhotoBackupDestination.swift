import Foundation

/// Where this device's photos go: one folder of one library.
struct PhotoBackupDestination: Codable, Equatable, Hashable, Sendable {
    let library: PhotoBackupLibrary
    let folder: PhotoBackupFolder
}
