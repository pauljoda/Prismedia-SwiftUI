import Foundation

/// Which photos to show. Every photo read takes the same filters, so the timeline, its photos, and its
/// covers always match.
struct PhotoFilters: Hashable, Sendable {
    var query = ""
    var isFavorite: Bool?
    var isOrganized: Bool?
    var isNsfw: Bool?
    var ratingMinimum: Int?
    var isUnrated = false
    var libraryID: UUID?
    var albumID: UUID?
    /// Only photos that have every one of these tags.
    var tagIDs: Set<UUID> = []
    var isUntagged = false
    var days: PhotoDayRange?
    var area: PhotoArea?

    var queryItems: [URLQueryItem] {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let tags = tagIDs.map { $0.uuidString.lowercased() }.sorted().joined(separator: ",")
        let values: [(String, String?)] = [
            ("query", query.isEmpty ? nil : query),
            ("favorite", isFavorite.map(String.init)),
            ("organized", isOrganized.map(String.init)),
            ("nsfw", isNsfw.map(String.init)),
            ("ratingMin", ratingMinimum.map(String.init)),
            ("unrated", isUnrated ? "true" : nil),
            ("libraryRootId", libraryID?.uuidString.lowercased()),
            ("albumId", albumID?.uuidString.lowercased()),
            ("tagIds", tags.isEmpty ? nil : tags),
            ("untagged", isUntagged ? "true" : nil),
            ("takenFrom", days?.first.wireValue),
            ("takenTo", days?.last.wireValue),
            ("area", area?.wireValue),
        ]
        return values.compactMap { name, value in value.map { URLQueryItem(name: name, value: $0) } }
    }

    /// These filters within what a page shows.
    func narrowed(to scope: PhotoFilters) -> PhotoFilters {
        var filters = self
        filters.albumID = scope.albumID ?? albumID
        filters.tagIDs.formUnion(scope.tagIDs)
        filters.isUntagged = scope.isUntagged || isUntagged
        filters.days = scope.days ?? days
        filters.area = scope.area ?? area
        return filters
    }
}
