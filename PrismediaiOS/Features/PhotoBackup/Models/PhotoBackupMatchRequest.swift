import Foundation

struct PhotoBackupMatchRequest: Encodable, Sendable {
    let rootId: UUID
    let folder: String
    let name: String
    let sizeBytes: Int64
    let sha256: String
}
