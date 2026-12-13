import Foundation

/// An image library that can receive this device's photos.
struct PhotoBackupLibrary: Codable, Equatable, Hashable, Identifiable, Sendable {
    let id: UUID
    let label: String
}
