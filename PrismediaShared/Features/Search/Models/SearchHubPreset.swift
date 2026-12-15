import Foundation

/// A shortcut is just a set of editable library filters. Its preview and results use the same query.
enum SearchHubPreset: CaseIterable, Identifiable {
    case movieNight, unreadBooks, favorites

    var id: Self { self }

    var title: String {
        switch self {
        case .movieNight: "Movie Night"
        case .unreadBooks: "Unread Books"
        case .favorites: "Favorites"
        }
    }

    var subtitle: String {
        switch self {
        case .movieNight: "Unwatched · On disk · Up to 2 hr"
        case .unreadBooks: "On disk and ready to read"
        case .favorites: "Across your library"
        }
    }

    var symbol: String {
        switch self {
        case .movieNight: "film"
        case .unreadBooks: "book"
        case .favorites: "heart"
        }
    }

    var filters: SearchHubFilterState {
        switch self {
        case .movieNight:
            SearchHubFilterState(
                selectedKinds: [.movie], status: PrismediaContractCodes.EntityListStatus.unwatched,
                hasFile: true, durationMaxSeconds: 2 * 60 * 60
            )
        case .unreadBooks:
            SearchHubFilterState(
                selectedKinds: [.book], status: PrismediaContractCodes.EntityListStatus.unwatched,
                hasFile: true
            )
        case .favorites:
            SearchHubFilterState(favorite: true)
        }
    }
}
