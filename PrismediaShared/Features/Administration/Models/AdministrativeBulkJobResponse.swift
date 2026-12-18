import Foundation

public struct AdministrativeBulkJobResponse: Decodable, Sendable {
    public let enqueued: Int
    public let skipped: Int

    public init(enqueued: Int, skipped: Int) {
        self.enqueued = enqueued
        self.skipped = skipped
    }
}

extension AdministrativeBulkJobResponse {
    private enum CodingKeys: String, CodingKey { case enqueued, skipped }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        enqueued = try PrismediaDecoding.integer(from: fields, forKey: .enqueued)
        skipped = try PrismediaDecoding.integer(from: fields, forKey: .skipped)
    }
}
