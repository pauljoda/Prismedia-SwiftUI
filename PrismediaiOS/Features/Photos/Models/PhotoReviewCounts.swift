/// Number of photos, or of groups, in each review list.
struct PhotoReviewCounts: Decodable, Hashable, Sendable {
    private struct Entry: Decodable {
        let list: String
        let count: Int
    }

    private enum CodingKeys: CodingKey {
        case lists
    }

    private var counts: [PhotoReviewList: Int]

    init(_ counts: [PhotoReviewList: Int] = [:]) {
        self.counts = counts
    }

    init(from decoder: Decoder) throws {
        let entries = try decoder.container(keyedBy: CodingKeys.self).decode([Entry].self, forKey: .lists)
        counts = entries.reduce(into: [:]) { counts, entry in
            if let list = PhotoReviewList.allCases.first(where: { $0.code == entry.list }) {
                counts[list] = entry.count
            }
        }
    }

    subscript(list: PhotoReviewList) -> Int { counts[list] ?? 0 }
}
