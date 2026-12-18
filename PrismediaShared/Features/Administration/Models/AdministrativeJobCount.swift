import Foundation

public struct AdministrativeJobCount: Decodable, Identifiable, Hashable, Sendable {
    public var id: String { "\(type):\(status)" }
    public let type: String
    public let status: String
    public let count: Int
}

extension AdministrativeJobCount {
    private enum CodingKeys: String, CodingKey { case type, status, count }
    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        type = try fields.decode(String.self, forKey: .type)
        status = try fields.decode(String.self, forKey: .status)
        count = try PrismediaDecoding.integer(from: fields, forKey: .count)
    }
}
