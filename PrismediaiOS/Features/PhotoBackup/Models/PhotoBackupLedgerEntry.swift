import Foundation

/// Records that one part of a photo library item is on the server.
struct PhotoBackupLedgerEntry: Codable, Equatable, Sendable {
    let asset: String
    let part: PhotoBackupPart
    /// The item's modification date when the part was sent, which tells a later edit apart.
    let modifiedAt: Date?
}
