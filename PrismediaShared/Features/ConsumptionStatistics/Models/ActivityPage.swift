import Foundation

struct ActivityPage: Sendable {
    var entries: [ActivityEntry] = []
    var nextCursor: String?
    var nextOffset: Int?
    var hasMore: Bool { nextCursor != nil || nextOffset != nil }

    /// A newly recorded event can slide the window between offset requests.
    mutating func append(_ page: Self) {
        var seen = Set(entries.map(\.id))
        entries.append(contentsOf: page.entries.filter { seen.insert($0.id).inserted })
        nextCursor = page.nextCursor
        nextOffset = page.nextOffset
    }
}
