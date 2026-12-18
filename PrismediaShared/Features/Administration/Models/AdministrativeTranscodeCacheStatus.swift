import Foundation

public struct AdministrativeTranscodeCacheStatus: Decodable, Sendable {
    public let usedBytes: Int64
    public let maxBytes: Int64
}

extension AdministrativeTranscodeCacheStatus {
    private enum CodingKeys: String, CodingKey { case usedBytes, maxBytes }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        usedBytes = try PrismediaDecoding.integer64(from: fields, forKey: .usedBytes)
        maxBytes = try PrismediaDecoding.integer64(from: fields, forKey: .maxBytes)
    }
}
