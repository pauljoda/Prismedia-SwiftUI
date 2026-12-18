import Foundation

public struct AdministrativeSettingConstraints: Decodable, Hashable, Sendable {
    public let minimum: Double?
    public let maximum: Double?
    public let step: Double?
    public let minItems: Int?
    public let maxItems: Int?

    enum CodingKeys: String, CodingKey {
        case minimum = "min"
        case maximum = "max"
        case step, minItems, maxItems
    }
}

extension AdministrativeSettingConstraints {
    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        minimum = try PrismediaDecoding.optionalDouble(from: fields, forKey: .minimum)
        maximum = try PrismediaDecoding.optionalDouble(from: fields, forKey: .maximum)
        step = try PrismediaDecoding.optionalDouble(from: fields, forKey: .step)
        minItems = try PrismediaDecoding.optionalInteger(from: fields, forKey: .minItems)
        maxItems = try PrismediaDecoding.optionalInteger(from: fields, forKey: .maxItems)
    }
}
