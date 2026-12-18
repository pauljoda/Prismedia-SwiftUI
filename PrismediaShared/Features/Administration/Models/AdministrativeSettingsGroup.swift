import Foundation

public struct AdministrativeSettingsGroup: Decodable, Identifiable, Hashable, Sendable {
    public let key: String
    public let label: String
    public let description: String
    public let order: Int
    public let settings: [AdministrativeSetting]
    public var id: String { key }
}

extension AdministrativeSettingsGroup {
    private enum CodingKeys: String, CodingKey { case key, label, description, order, settings }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        key = try fields.decode(String.self, forKey: .key)
        label = try fields.decode(String.self, forKey: .label)
        description = try fields.decode(String.self, forKey: .description)
        order = try PrismediaDecoding.integer(from: fields, forKey: .order)
        settings = try fields.decode([AdministrativeSetting].self, forKey: .settings)
    }
}
