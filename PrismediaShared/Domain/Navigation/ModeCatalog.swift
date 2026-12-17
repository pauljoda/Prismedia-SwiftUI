import Foundation

/// Native app-shell catalog. This mirrors the web app's broad navigation while
/// allowing the compact iOS rail to adapt to the active section.
public enum ModeCatalog {
    #if os(iOS)
        private static let home = destination("dashboard", "Home", "house", content: .dashboard)
    #else
        private static let home = destination("dashboard", "Dashboard", "rectangle.3.group", content: .dashboard)
    #endif

    #if os(iOS) || os(macOS)
        public static let overview = AppMode(
            id: "overview",
            title: "Overview",
            systemImage: "house",
            destinations: [
                home,
                entityDestination("overview-collections", "Collections", "square.stack.3d.up", kind: .collection),
                destination("favorites", "Favorites", "heart", content: .favorites),
                destination("stats", "Stats", "chart.line.uptrend.xyaxis", content: .playbackStatistics),
            ],
            preferredTabDestinationIDs: ["dashboard", "favorites", "stats"]
        )
    #else
        public static let overview = AppMode(
            id: "overview",
            title: "Overview",
            systemImage: "house",
            destinations: [
                home,
                entityDestination("overview-collections", "Collections", "square.stack.3d.up", kind: .collection),
                destination("favorites", "Favorites", "heart", content: .favorites),
                destination("stats", "Stats", "chart.line.uptrend.xyaxis", content: .playbackStatistics),
            ]
        )
    #endif

    public static let video = AppMode(
        id: "video",
        title: "Video",
        systemImage: "play.rectangle",
        destinations: [
            entityDestination("videos", "Videos", "film", kind: .video),
            entityDestination("movies", "Movies", "movieclapper", kind: .movie),
            entityDestination("series", "Series", "rectangle.stack", kind: .videoSeries),
        ]
    )

    public static let images = AppMode(
        id: "images",
        title: "Images",
        systemImage: "photo.stack",
        destinations: [
            entityDestination("images", "Images", "photo", kind: .image),
            entityDestination("galleries", "Galleries", "photo.on.rectangle.angled", kind: .gallery),
        ]
    )

    #if os(iOS)
        /// What everyone sees. Administrators also review photos.
        public static let photos = photosMode(photosDestinations)
        public static let photosForAdministrators = photosMode(
            photosDestinations + [photosDestination(.review, "Review", "checkmark.rectangle.stack")])

        private static let photosDestinations = [
            photosDestination(.timeline, "Timeline", "photo.on.rectangle"),
            photosDestination(.albums, "Albums", "rectangle.stack"),
            photosDestination(.map, "Map", "map"),
            photosDestination(.tags, "Tags", "tag"),
        ]

        private static func photosMode(_ destinations: [AppDestination]) -> AppMode {
            AppMode(id: "photos", title: "Photos", systemImage: "photo.on.rectangle", destinations: destinations)
        }

        private static func photosDestination(
            _ photos: PhotosDestination,
            _ title: String,
            _ systemImage: String
        ) -> AppDestination {
            destination(photos.rawValue, title, systemImage, content: .photos(photos))
        }
    #endif

    public static let audio = AppMode(
        id: "audio",
        title: "Audio",
        systemImage: "waveform",
        destinations: [
            entityDestination("albums", "Albums", "square.stack", kind: .audioLibrary),
            entityDestination("artists", "Artists", "music.mic", kind: .musicArtist),
            entityDestination("tracks", "Tracks", "music.note.list", kind: .audioTrack),
            entityDestination(
                "audio-collections", "Playlists", "rectangle.stack.badge.play", kind: .collection),
        ]
    )

    public static let books = AppMode(
        id: "books",
        title: "Books",
        systemImage: "books.vertical",
        destinations: [
            entityDestination("books", "Books", "book", kind: .book),
            entityDestination("authors", "Authors", "signature", kind: .bookAuthor),
            entityDestination(
                "comics",
                "Comics",
                "book.pages",
                kind: .comicSeries
            ),
            entityDestination(
                "ebooks",
                "eBooks",
                "book.closed",
                query: EntityListQuery(
                    kind: .book,
                    bookType: "book,novel",
                    bookFormat: "epub,pdf"
                )
            ),
        ]
    )

    public static let browse = AppMode(
        id: "browse",
        title: "Browse",
        systemImage: "square.grid.2x2",
        destinations: [
            entityDestination(
                "collections",
                "Collections",
                "square.stack.3d.up",
                query: EntityListQuery(kind: .collection)
            ),
            entityDestination("people", "People", "person.2", kind: .person),
            entityDestination("studios", "Studios", "building.2", kind: .studio),
            entityDestination("tags", "Tags", "tag", kind: .tag),
        ]
    )

    #if os(iOS) || os(macOS)
        public static let manage = AppMode(
            id: "manage",
            title: "Manage",
            systemImage: "square.and.pencil",
            requiresAdmin: true,
            destinations: [
                manageDestination(.files, "Files", "folder.badge.gearshape"),
                manageDestination(.identify, "Identify", "doc.viewfinder"),
                manageDestination(.request, "Request", "paperplane"),
                destination("release-calendar", "Calendar", "calendar", content: .releaseCalendar),
            ],
            preferredTabDestinationIDs: ["files", "identify", "request", "release-calendar"]
        )

        public static let requestManagement = AppMode(
            id: "request-management",
            title: "Request",
            systemImage: "paperplane",
            destinations: [
                manageDestination(.request, "Request", "paperplane")
            ]
        )
    #endif

    #if os(iOS)
        static let attention = destination("attention", "Attention", "checklist", content: .attention)
    #endif

    private static var operationDestinations: [AppDestination] {
        let tools = [
            administrativeDestination(.plugins, "Plugins", "puzzlepiece.extension"),
            administrativeDestination(.jobs, "Jobs", "waveform.path.ecg"),
            administrativeDestination(.settings, "Settings", "gearshape"),
        ]
        #if os(iOS)
            return [attention] + tools
        #else
            return tools
        #endif
    }

    public static let operate = AppMode(
        id: "operate",
        title: "Operate",
        systemImage: "wrench.and.screwdriver",
        requiresAdmin: true,
        destinations: operationDestinations
    )

    #if os(iOS) || os(macOS)
        public static let libraryManagement = AppMode(
            id: "library-management",
            title: "Settings",
            systemImage: "folder.badge.gearshape",
            destinations: [
                administrativeDestination(.settings, "Settings", "gearshape")
            ]
        )
    #endif

    #if os(tvOS)
        public static let all: [AppMode] = [overview, video, images, audio, books, browse, operate]
    #elseif os(iOS)
        public static let all: [AppMode] = [
            overview, video, photosForAdministrators, images, audio, books, browse, manage, operate,
        ]
    #else
        public static let all: [AppMode] = [overview, video, images, audio, books, browse, manage, operate]
    #endif

    public static func modes(for user: UserAccount?) -> [AppMode] {
        var modes = all.filter { !$0.requiresAdmin || user?.isAdmin == true }
        #if os(iOS)
            if user?.isAdmin != true {
                modes = modes.map { $0.id == photos.id ? photos : $0 }
            }
        #endif
        #if os(iOS) || os(macOS)
            if user?.isAdmin != true {
                if user?.canRequestContent == true {
                    modes.append(requestManagement)
                }
                if user?.canCreateLibraries == true {
                    modes.append(libraryManagement)
                }
            }
        #endif
        return modes
    }

    public static func mode(containing destinationID: String) -> AppMode? {
        all.first { $0.destination(id: destinationID) != nil }
    }

    public static func canonicalDestination(
        for entityKind: EntityKind
    ) -> (mode: AppMode, destination: AppDestination)? {
        guard let destinationID = entityKind.definition?.navigation?.destinationID else { return nil }
        guard
            let mode = mode(containing: destinationID),
            let destination = mode.destination(id: destinationID)
        else {
            return nil
        }
        return (mode, destination)
    }

    private static func destination(
        _ id: String,
        _ title: String,
        _ systemImage: String,
        content: AppDestinationContent
    ) -> AppDestination {
        AppDestination(id: id, title: title, systemImage: systemImage, content: content)
    }

    private static func entityDestination(
        _ id: String,
        _ title: String,
        _ systemImage: String,
        kind: EntityKind
    ) -> AppDestination {
        return entityDestination(
            id,
            title,
            systemImage,
            query: EntityListQuery(kind: kind)
        )
    }

    private static func entityDestination(
        _ id: String,
        _ title: String,
        _ systemImage: String,
        query: EntityListQuery
    ) -> AppDestination {
        var query = query
        query.sort = PrismediaContractCodes.EntityListSort.dateAdded
        query.sortDescending = true

        return AppDestination(
            id: id,
            title: title,
            systemImage: systemImage,
            content: .entityList(EntityListDestination(query: query))
        )
    }

    private static func administrativeDestination(
        _ administration: AdministrativeDestination,
        _ title: String,
        _ systemImage: String
    ) -> AppDestination {
        AppDestination(
            id: administration.rawValue,
            title: title,
            systemImage: systemImage,
            content: .administration(administration)
        )
    }

    #if os(iOS) || os(macOS)
        private static func manageDestination(
            _ manage: ManageDestination,
            _ title: String,
            _ systemImage: String
        ) -> AppDestination {
            AppDestination(
                id: manage.rawValue,
                title: title,
                systemImage: systemImage,
                content: .manage(manage)
            )
        }
    #endif
}
