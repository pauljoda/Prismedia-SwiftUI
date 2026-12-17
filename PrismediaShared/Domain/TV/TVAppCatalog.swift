import Foundation

public enum TVAppCatalog {
    static let music = TVAppTab(id: "music", title: "Music", systemImage: "music.note")
    static let musicSections: [TVAppTab] = ModeCatalog.audio.destinations.compactMap { destination in
        guard case .entityList(let list) = destination.content,
            let kind = list.query.kind, kind == .collection || TVPlaybackCatalogPolicy.musicKinds.contains(kind)
        else { return nil }
        return TVAppTab(
            id: destination.id, title: destination.title, systemImage: destination.systemImage,
            query: list.query
        )
    }

    static let search = TVAppTab(
        id: "search",
        title: "Search",
        systemImage: "magnifyingglass",
        query: EntityListQuery(
            kinds: [.movie, .video, .videoSeries, .gallery, .collection] + TVPlaybackCatalogPolicy.musicKinds,
            sort: PrismediaContractCodes.EntityListSort.dateAdded,
            sortDescending: true
        )
    )

    static let searchSections = [
        TVAppTab(id: search.id, title: "Titles", systemImage: search.systemImage, query: search.query)
    ] + ModeCatalog.browse.destinations.compactMap { destination -> TVAppTab? in
        guard case .entityList(let list) = destination.content,
            let kind = list.query.kind, TVPlaybackCatalogPolicy.profileKinds.contains(kind)
        else { return nil }
        return TVAppTab(
            id: destination.id, title: destination.title, systemImage: destination.systemImage,
            query: EntityListQuery(kind: kind, sort: PrismediaContractCodes.EntityListSort.title, sortDescending: false)
        )
    }

    public static let tabs = [
        TVAppTab(id: "home", title: "Home", systemImage: "house"),
        TVAppTab(
            id: "movies",
            title: "Movies",
            systemImage: "movieclapper",
            query: EntityListQuery(kind: .movie, sort: PrismediaContractCodes.EntityListSort.dateAdded, sortDescending: true)
        ),
        TVAppTab(
            id: "series",
            title: "Series",
            systemImage: "rectangle.stack",
            query: EntityListQuery(kind: .videoSeries, sort: PrismediaContractCodes.EntityListSort.dateAdded, sortDescending: true)
        ),
        TVAppTab(
            id: "videos",
            title: "Videos",
            systemImage: "film",
            query: EntityListQuery(kind: .video, sort: PrismediaContractCodes.EntityListSort.dateAdded, sortDescending: true)
        ),
        music,
        TVAppTab(
            id: "galleries",
            title: "Galleries",
            systemImage: "photo.on.rectangle.angled",
            query: EntityListQuery(kind: .gallery, sort: PrismediaContractCodes.EntityListSort.dateAdded, sortDescending: true)
        ),
        TVAppTab(
            id: "collections",
            title: "Collections",
            systemImage: "square.stack.3d.up",
            query: EntityListQuery(kind: .collection, sort: PrismediaContractCodes.EntityListSort.dateAdded, sortDescending: true)
        ),
        search,
        TVAppTab(
            id: "account",
            title: "Settings",
            systemImage: "gearshape"
        ),
    ]

    public static let homeShelves = [
        TVHomeShelf(
            id: "in-progress",
            title: "Continue Watching",
            systemImage: "play.circle",
            query: EntityListQuery(
                kinds: [.movie, .video, .videoSeries, .videoSeason],
                sort: PrismediaContractCodes.EntityListSort.lastActive,
                sortDescending: true,
                status: "in-progress"
            ),
            limit: 20
        ),
        TVHomeShelf(
            id: "recently-watched",
            title: "Recently Watched",
            systemImage: "clock.arrow.circlepath",
            query: EntityListQuery(
                kinds: [.movie, .video, .videoSeries, .videoSeason],
                sort: PrismediaContractCodes.EntityListSort.lastActive,
                sortDescending: true,
                status: "watched"
            ),
            limit: 20
        ),
        TVHomeShelf(
            id: "movies",
            title: "Recently Added Movies",
            systemImage: "movieclapper",
            query: EntityListQuery(kind: .movie, sort: PrismediaContractCodes.EntityListSort.dateAdded, sortDescending: true),
            limit: 20,
            destinationTabID: "movies"
        ),
        TVHomeShelf(
            id: "series",
            title: "Recently Added Series",
            systemImage: "rectangle.stack",
            query: EntityListQuery(kind: .videoSeries, sort: PrismediaContractCodes.EntityListSort.dateAdded, sortDescending: true),
            limit: 20,
            destinationTabID: "series"
        ),
    ]
}
