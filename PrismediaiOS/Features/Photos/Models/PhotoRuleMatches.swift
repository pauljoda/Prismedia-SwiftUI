/// The photos that rules match right now.
struct PhotoRuleMatches: Decodable, Hashable, Sendable {
    struct Item: Decodable, Hashable, Sendable {
        let entity: EntityThumbnail
    }

    let total: Int
    /// A few of the matches.
    let sample: [Item]
}
