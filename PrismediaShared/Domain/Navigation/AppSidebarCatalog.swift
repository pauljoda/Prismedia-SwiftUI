public enum AppSidebarCatalog {
    public static func sections(for user: UserAccount?) -> [AppSidebarSection] {
        var sections = publicSections
        #if os(iOS)
            let photos = user?.isAdmin == true ? ModeCatalog.photosForAdministrators : ModeCatalog.photos
            sections.insert(
                AppSidebarSection(
                    id: photos.id,
                    title: photos.title,
                    items: photos.destinations.map { item(in: photos, destinationID: $0.id) }
                ),
                at: 2)
        #endif
        #if os(iOS) || os(macOS)
            if user?.isAdmin == true {
                sections.append(operateSection)
            } else {
                var items: [AppSidebarItem] = []
                if user?.canRequestContent == true {
                    items.append(item(in: ModeCatalog.requestManagement, destinationID: "request"))
                }
                if user?.canCreateLibraries == true {
                    items.append(item(in: ModeCatalog.libraryManagement, destinationID: "settings"))
                }
                if !items.isEmpty {
                    sections.append(AppSidebarSection(id: "member-management", title: "Manage", items: items))
                }
            }
        #endif
        return sections
    }

    private static let publicSections = [
        AppSidebarSection(
            id: "overview",
            title: "Overview",
            items: overviewItems
        ),
        AppSidebarSection(
            id: "video",
            title: "Video",
            items: [
                item(in: ModeCatalog.video, destinationID: "movies"),
                item(in: ModeCatalog.video, destinationID: "series"),
                item(in: ModeCatalog.video, destinationID: "videos"),
            ]
        ),
        AppSidebarSection(
            id: "images",
            title: "Images",
            items: [
                item(in: ModeCatalog.images, destinationID: "galleries"),
                item(in: ModeCatalog.images, destinationID: "images"),
            ]
        ),
        AppSidebarSection(
            id: "audio",
            title: "Audio",
            items: [
                item(in: ModeCatalog.audio, destinationID: "albums"),
                item(in: ModeCatalog.audio, destinationID: "artists"),
                item(in: ModeCatalog.audio, destinationID: "tracks"),
                item(in: ModeCatalog.audio, destinationID: "audio-collections"),
            ]
        ),
        AppSidebarSection(
            id: "books",
            title: "Books",
            items: [
                item(in: ModeCatalog.books, destinationID: "authors"),
                item(in: ModeCatalog.books, destinationID: "books"),
                item(in: ModeCatalog.books, destinationID: "comics"),
                item(in: ModeCatalog.books, destinationID: "ebooks"),
            ]
        ),
        AppSidebarSection(
            id: "browse",
            title: "Browse",
            items: [
                item(in: ModeCatalog.browse, destinationID: "people"),
                item(in: ModeCatalog.browse, destinationID: "studios"),
                item(in: ModeCatalog.browse, destinationID: "tags"),
                item(in: ModeCatalog.browse, destinationID: "collections"),
            ]
        ),
    ]

    private static var overviewItems: [AppSidebarItem] {
        var values = [
            item(in: ModeCatalog.overview, destinationID: "dashboard"),
            item(in: ModeCatalog.overview, destinationID: "favorites"),
        ]
        values.append(
            AppSidebarItem(
                id: "search",
                title: "Search",
                systemImage: "magnifyingglass",
                selection: .search
            )
        )
        values.append(item(in: ModeCatalog.overview, destinationID: "stats"))
        return values
    }

    #if os(iOS) || os(macOS)
        private static var operateSection: AppSidebarSection {
            let tools = [
                item(in: ModeCatalog.manage, destinationID: "files"),
                item(in: ModeCatalog.manage, destinationID: "identify"),
                item(in: ModeCatalog.manage, destinationID: "request"),
                item(in: ModeCatalog.manage, destinationID: "release-calendar"),
                item(in: ModeCatalog.operate, destinationID: "plugins"),
                item(in: ModeCatalog.operate, destinationID: "jobs"),
                item(in: ModeCatalog.operate, destinationID: "settings"),
            ]
            #if os(iOS)
                let attention = item(in: ModeCatalog.operate, destinationID: ModeCatalog.attention.id, title: "Needs Attention")
                return AppSidebarSection(id: "operate", title: "Operate", items: [attention] + tools)
            #else
                return AppSidebarSection(id: "operate", title: "Operate", items: tools)
            #endif
        }

    #endif

    private static func item(
        in mode: AppMode,
        destinationID: String,
        title: String? = nil
    ) -> AppSidebarItem {
        guard let destination = mode.destination(id: destinationID) else {
            preconditionFailure("Unknown sidebar destination: \(destinationID)")
        }

        return AppSidebarItem(
            id: destination.id,
            title: title ?? destination.title,
            systemImage: destination.systemImage,
            selection: .destination(modeID: mode.id, destinationID: destination.id)
        )
    }
}
