/// A run of photos in timeline order.
struct PhotoPage: Decodable, Sendable {
    let items: [EntityThumbnail]
    /// Number of matching photos; a change means the timeline is out of date.
    let totalCount: Int
}
