import Foundation

struct ManualImportSelection: Encodable, Sendable {
    let sourceRelativePath: String
    let targetEntityID: UUID

    private enum CodingKeys: String, CodingKey {
        case sourceRelativePath
        case targetEntityID = "targetEntityId"
    }
}
