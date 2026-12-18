enum FavoritesOrder: String, CaseIterable, Sendable {
    case recent = "Recently Favorited"
    case highest = "Highest Rated"
    case active = "Recently Active"
    case title = "Title"

    var code: String {
        typealias Sort = PrismediaContractCodes.EntityListSort
        switch self {
        case .recent: return Sort.favoritedAt
        case .highest: return Sort.rating
        case .active: return Sort.lastActive
        case .title: return Sort.title
        }
    }
}
