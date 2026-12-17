import Foundation

struct ManualImportTarget: Decodable, Identifiable, Sendable {
    let id: UUID
    let title: String
    let position: Int?

    var label: String { position.map { String(format: "%02d", $0) + " · " + title } ?? title }

    private enum CodingKeys: String, CodingKey {
        case id = "entityId"
        case title, position
    }

    init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        id = try fields.decode(UUID.self, forKey: .id)
        title = try fields.decode(String.self, forKey: .title)
        position = try PrismediaDecoding.optionalInteger(from: fields, forKey: .position)
    }
}
