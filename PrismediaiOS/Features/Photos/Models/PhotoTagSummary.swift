/// The tags of a set of photos, the most used first.
struct PhotoTagSummary: Decodable, Hashable, Sendable {
    let tags: [PhotoTag]
    let untaggedCount: Int
    let totalCount: Int
}
