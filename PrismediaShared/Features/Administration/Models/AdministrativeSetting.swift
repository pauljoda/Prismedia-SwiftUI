import Foundation

public struct AdministrativeSetting: Decodable, Identifiable, Hashable, Sendable {
    public let key: String
    public let groupKey: String
    public let label: String
    public let description: String
    public let type: String
    public let value: AdministrativeJSONValue
    public let defaultValue: AdministrativeJSONValue
    public let isDefault: Bool
    public let order: Int
    public let constraints: AdministrativeSettingConstraints?
    public let options: [AdministrativeSettingOption]
    public let inputKind: String?
    public let applyHint: String?
    public var id: String { key }

    public var controlKind: AdministrativeSettingControlKind {
        if key == PrismediaContractCodes.SettingKey.identifyDefaultProviders, value.stringMapValue != nil {
            return .providerDefaults
        }
        return switch type {
        case "boolean": .boolean
        case "integer": .integer
        case "decimal": .decimal
        case "select": .select
        case "string": .text
        case "stringList": .stringList
        case "weightedTermList": .weightedTermList
        default: .unsupported
        }
    }
}

extension AdministrativeSetting {
    private enum CodingKeys: String, CodingKey {
        case key, groupKey, label, description, type, value, defaultValue, isDefault, order
        case constraints, options, inputKind, applyHint
    }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        key = try fields.decode(String.self, forKey: .key)
        groupKey = try fields.decode(String.self, forKey: .groupKey)
        label = try fields.decode(String.self, forKey: .label)
        description = try fields.decode(String.self, forKey: .description)
        type = try fields.decode(String.self, forKey: .type)
        value = try fields.decode(AdministrativeJSONValue.self, forKey: .value)
        defaultValue = try fields.decode(AdministrativeJSONValue.self, forKey: .defaultValue)
        isDefault = try fields.decode(Bool.self, forKey: .isDefault)
        order = try PrismediaDecoding.integer(from: fields, forKey: .order)
        constraints = try fields.decodeIfPresent(AdministrativeSettingConstraints.self, forKey: .constraints)
        options = try fields.decode([AdministrativeSettingOption].self, forKey: .options)
        inputKind = try fields.decodeIfPresent(String.self, forKey: .inputKind)
        applyHint = try fields.decodeIfPresent(String.self, forKey: .applyHint)
    }
}
