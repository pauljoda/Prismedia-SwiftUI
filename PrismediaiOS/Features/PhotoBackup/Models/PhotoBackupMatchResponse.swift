import Foundation

struct PhotoBackupMatchResponse: Decodable, Sendable {
    /// Where the identical photo is already stored, or `nil` when it must be uploaded.
    let path: String?
}
