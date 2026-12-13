import Foundation

struct PhotoBackupFolderCreateRequest: Encodable, Sendable {
    let rootId: UUID
    let parentPath: String
    let name: String
}
