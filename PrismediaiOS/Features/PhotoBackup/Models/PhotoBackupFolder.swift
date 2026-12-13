import Foundation

/// A server folder that can hold this device's photos. Its name is the gallery's title.
struct PhotoBackupFolder: Codable, Equatable, Hashable, Identifiable, Sendable {
    let path: String
    let name: String

    var id: String { path }
}
