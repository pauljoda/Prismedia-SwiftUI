import Foundation

/// The server's acknowledged offset in a temporary upload.
public struct AssistantUpload: Decodable, Sendable {
    public let id: UUID
    public let bytes: Int64
    public let received: Int64

    private enum CodingKeys: String, CodingKey { case id, bytes, received }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(UUID.self, forKey: .id)
        bytes = try PrismediaDecoding.integer64(from: values, forKey: .bytes)
        received = try PrismediaDecoding.integer64(from: values, forKey: .received)
    }
}
