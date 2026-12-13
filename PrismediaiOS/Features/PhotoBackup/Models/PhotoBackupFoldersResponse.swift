import Foundation

struct PhotoBackupFoldersResponse: Decodable, Sendable {
    let folders: [PhotoBackupFolder]
}
