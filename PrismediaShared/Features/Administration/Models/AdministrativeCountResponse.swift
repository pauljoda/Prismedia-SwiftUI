import Foundation

public struct AdministrativeCountResponse: Decodable, Sendable {
    public let cancelled: Int?
    public let cleared: Int?

    public init(cancelled: Int? = nil, cleared: Int? = nil) {
        self.cancelled = cancelled
        self.cleared = cleared
    }
}

extension AdministrativeCountResponse {
    private enum CodingKeys: String, CodingKey { case cancelled, cleared }
    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        cancelled = try PrismediaDecoding.optionalInteger(from: fields, forKey: .cancelled)
        cleared = try PrismediaDecoding.optionalInteger(from: fields, forKey: .cleared)
    }
}
