import Foundation

struct PhotoBackupLibrariesResponse: Decodable, Sendable {
    let libraries: [PhotoBackupLibrary]
}
