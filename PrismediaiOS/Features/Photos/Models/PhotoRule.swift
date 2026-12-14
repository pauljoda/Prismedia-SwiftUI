import Foundation

/// A comparison, or a group of them.
enum PhotoRule: Decodable, Hashable, Identifiable, Sendable {
    case condition(PhotoRuleCondition)
    indirect case group(PhotoRuleGroup)

    private enum CodingKeys: CodingKey {
        case type
    }

    var id: UUID {
        switch self {
        case .condition(let condition): condition.id
        case .group(let group): group.id
        }
    }

    init(from decoder: Decoder) throws {
        let type = try decoder.container(keyedBy: CodingKeys.self).decode(String.self, forKey: .type)
        self =
            type == "group"
            ? .group(try PhotoRuleGroup(from: decoder)) : .condition(try PhotoRuleCondition(from: decoder))
    }
}
