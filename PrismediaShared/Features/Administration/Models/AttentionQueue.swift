import Foundation

/// A queue total and a small ordered sample of entity or acquisition IDs.
struct AttentionQueue: Equatable, Sendable {
    let count: Int
    let previewIds: [UUID]
}

extension AttentionQueue: Decodable {
    private enum CodingKeys: String, CodingKey { case count, previewIds }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        count = try values.decodeFlexibleInt(forKey: .count)
        previewIds = try values.decode([UUID].self, forKey: .previewIds)
    }
}
