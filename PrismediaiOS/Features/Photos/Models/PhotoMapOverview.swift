/// What the map holds before any of it is drawn.
struct PhotoMapOverview: Decodable, Hashable, Sendable {
    struct Day: Decodable, Hashable, Sendable {
        let date: LocalDay
        let count: Int
    }

    /// Area around the matching photos, or nil when none has a place.
    let area: PhotoArea?
    let placedCount: Int
    let unplacedCount: Int
    /// Days that have photos with a place, oldest first, whichever dates were asked for.
    let days: [Day]
}
