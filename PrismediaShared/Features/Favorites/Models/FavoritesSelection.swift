import Foundation

/// The compact tab and regular sidebar share the same filters, never results or cached artwork.
struct FavoritesSelection: Hashable, Sendable {
    var section = FavoritesTab.favorites
    var search = ""
    var kind: EntityKind?
    var minimumRating: Int?
    var hasFile: Bool?
    var sort = FavoritesOrder.recent

    var isFiltered: Bool { kind != nil || minimumRating != nil || hasFile != nil }
    var term: String { search.trimmingCharacters(in: .whitespacesAndNewlines) }

    var query: EntityListQuery {
        EntityListQuery(
            kind: kind,
            sort: sort.code,
            sortDescending: sort != .title,
            favorite: section == .favorites ? true : nil,
            ratingMin: minimumRating ?? (section == .rated ? 1 : nil),
            hasFile: hasFile
        )
    }

    mutating func clearFilters() {
        kind = nil
        minimumRating = nil
        hasFile = nil
    }

    mutating func select(_ tab: FavoritesTab) {
        guard section != tab else { return }
        section = tab
        if tab == .rated, sort == .recent { sort = .highest }
        if tab == .favorites { sort = .recent }
    }
}
