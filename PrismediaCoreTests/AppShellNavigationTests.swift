import SwiftUI
import XCTest

@testable import PrismediaCore

final class AppShellNavigationTests: XCTestCase {
    func testLandscapePhoneKeepsCompactShellDuringFullscreenPlayback() {
        XCTAssertFalse(
            AppShellLayoutPolicy.usesWideShell(
                horizontalSizeClass: .regular,
                verticalSizeClass: .compact
            )
        )
        XCTAssertTrue(
            AppShellLayoutPolicy.usesWideShell(
                horizontalSizeClass: .regular,
                verticalSizeClass: .regular
            )
        )
    }

    func testSidebarCatalogMatchesTheWebNavigationHierarchy() {
        let sections = AppSidebarCatalog.sections(for: PrismediaPreviewData.user)

        XCTAssertEqual(
            sections.map(\.title),
            ["Overview", "Video", "Images", "Audio", "Books", "Browse", "Operate"]
        )
        XCTAssertEqual(
            sections[0].items.map(\.title),
            ["Dashboard", "Favorites", "Search", "Stats"]
        )
        XCTAssertEqual(
            ModeCatalog.overview.destinations.map(\.title),
            ["Dashboard", "Collections", "Favorites", "Stats"]
        )
        XCTAssertEqual(
            ModeCatalog.manage.destinations.map(\.title),
            ["Files", "Identify", "Request", "Calendar"]
        )
        XCTAssertEqual(
            ModeCatalog.manage.tabDestinations(selectedDestinationID: "files").map(\.title),
            ["Files", "Identify", "Request", "Calendar"]
        )
        XCTAssertNil(ModeCatalog.overview.destination(id: "account"))
        XCTAssertEqual(sections[1].items.map(\.title), ["Movies", "Series", "Videos"])
        XCTAssertEqual(sections[2].items.map(\.title), ["Galleries", "Images"])
        XCTAssertEqual(
            sections[3].items.map(\.title),
            ["Albums", "Artists", "Tracks", "Playlists"]
        )
        XCTAssertEqual(sections[4].items.map(\.title), ["Authors", "Books", "Comics", "eBooks"])
        XCTAssertEqual(
            sections[5].items.map(\.title),
            ["People", "Studios", "Tags", "Collections"]
        )
        XCTAssertEqual(
            sections[6].items.map(\.title),
            ["Files", "Identify", "Request", "Calendar", "Plugins", "Jobs", "Settings"]
        )
    }

    func testSidebarCatalogHidesOperateFromNonAdministrators() {
        let user = UserAccount(
            id: UUID(),
            username: "viewer",
            displayName: "Viewer",
            role: .member
        )

        XCTAssertEqual(
            AppSidebarCatalog.sections(for: user).map(\.title),
            ["Overview", "Video", "Images", "Audio", "Books", "Browse"]
        )
    }

    func testRequestPermissionExposesOnlyTheRequestDestinationToMembers() {
        let user = UserAccount(
            id: UUID(),
            username: "requester",
            displayName: "Requester",
            role: .member,
            canRequestContent: true
        )

        XCTAssertEqual(ModeCatalog.modes(for: user).last?.id, "request-management")
        XCTAssertEqual(AppSidebarCatalog.sections(for: user).last?.title, "Manage")
        XCTAssertEqual(AppSidebarCatalog.sections(for: user).last?.items.map(\.title), ["Request"])
        XCTAssertFalse(ModeCatalog.modes(for: user).contains(where: { $0.id == "manage" }))
        XCTAssertFalse(ModeCatalog.modes(for: user).contains(where: { $0.id == "operate" }))
    }

    func testLibraryCreatorsReceiveOnlyTheDedicatedManagementEntry() {
        let user = UserAccount(
            id: UUID(),
            username: "curator",
            displayName: "Curator",
            role: .member,
            canCreateLibraries: true
        )

        XCTAssertEqual(ModeCatalog.modes(for: user).last?.id, "library-management")
        XCTAssertEqual(AppSidebarCatalog.sections(for: user).last?.title, "Manage")
        XCTAssertEqual(AppSidebarCatalog.sections(for: user).last?.items.map(\.title), ["Settings"])
        XCTAssertFalse(ModeCatalog.modes(for: user).contains(where: { $0.id == "operate" }))
    }

    func testCanonicalEntityDestinationsDriveSearchAndDashboardPresentation() throws {
        let expectedDestinationIDs: [EntityKind: String] = [
            .video: "videos",
            .movie: "movies",
            .videoSeries: "series",
            .videoSeason: "series",
            .image: "images",
            .gallery: "galleries",
            .audioLibrary: "albums",
            .musicArtist: "artists",
            .audioTrack: "tracks",
            .book: "books",
            .bookAuthor: "authors",
            .bookChapter: "books",
            .comicSeries: "comics",
            .comicVolume: "comics",
            .comicInstallment: "comics",
            .collection: "collections",
            .person: "people",
            .studio: "studios",
            .tag: "tags",
        ]

        for (kind, expectedDestinationID) in expectedDestinationIDs {
            let canonical = try XCTUnwrap(ModeCatalog.canonicalDestination(for: kind))
            let search = try XCTUnwrap(SearchHubCatalog.navigationTarget(for: kind))

            XCTAssertEqual(canonical.destination.id, expectedDestinationID)
            XCTAssertEqual(search.mode.id, canonical.mode.id)
            XCTAssertEqual(search.destination, canonical.destination)

            if let dashboard = DashboardCatalog.section(for: kind) {
                XCTAssertEqual(dashboard.title, canonical.destination.title)
                XCTAssertEqual(
                    dashboard.systemImage,
                    kind == .audioLibrary ? "waveform" : canonical.destination.systemImage
                )
                XCTAssertEqual(dashboard.destinationID, canonical.destination.id)
                XCTAssertTrue(dashboard.query.sortDescending)

                guard case .entityList(let entityList) = canonical.destination.content else {
                    return XCTFail("Canonical destination for \(kind.rawValue) must be an entity list")
                }
                XCTAssertEqual(entityList.query.sort, PrismediaContractCodes.EntityListSort.dateAdded)
                XCTAssertTrue(entityList.query.sortDescending)
            }
        }
    }

    func testComicsDestinationUsesTheSerializedSeriesKind() throws {
        let destination = try XCTUnwrap(ModeCatalog.books.destination(id: "comics"))
        guard case .entityList(let entityList) = destination.content else {
            return XCTFail("Comics must use the shared Entity list destination.")
        }

        XCTAssertEqual(entityList.query.kind, .comicSeries)
        XCTAssertNil(entityList.query.bookType)
    }

    func testRootEntityLibrariesDefaultToNewestAdded() {
        let rootLibraries = ModeCatalog.all
            .flatMap(\.destinations)
            .compactMap { destination -> (AppDestination, EntityListDestination)? in
                guard case .entityList(let entityList) = destination.content else { return nil }
                return (destination, entityList)
            }

        XCTAssertFalse(rootLibraries.isEmpty)
        for (destination, entityList) in rootLibraries {
            XCTAssertEqual(
                entityList.query.sort,
                PrismediaContractCodes.EntityListSort.dateAdded,
                destination.id
            )
            XCTAssertTrue(entityList.query.sortDescending, destination.id)
        }

        for tab in TVAppCatalog.tabs where tab.query != nil {
            XCTAssertEqual(
                tab.query?.sort,
                PrismediaContractCodes.EntityListSort.dateAdded,
                tab.id
            )
            XCTAssertEqual(tab.query?.sortDescending, true, tab.id)
        }
    }

    func testGroupLandingUsesVisibleContentUntilTheUserChoosesATab() {
        var navigation = AppShellNavigation(mode: ModeCatalog.overview)
        navigation.select(mode: ModeCatalog.video)
        XCTAssertEqual(navigation.destinationID, "videos")

        navigation.select(mode: ModeCatalog.video, populatedKinds: [.movie, .videoSeries])
        XCTAssertEqual(navigation.destinationID, "movies")
        navigation.select(destinationID: "videos", in: ModeCatalog.video)
        navigation.select(mode: ModeCatalog.books, populatedKinds: [.comicSeries])
        XCTAssertEqual(navigation.destinationID, "comics")
        navigation.select(mode: ModeCatalog.video, populatedKinds: [.movie])
        XCTAssertEqual(navigation.destinationID, "videos")

        navigation.select(mode: ModeCatalog.audio, populatedKinds: [.collection, .audioTrack])
        XCTAssertEqual(navigation.destinationID, "tracks")
        navigation.select(mode: ModeCatalog.overview, populatedKinds: [.collection])
        XCTAssertEqual(navigation.destinationID, "dashboard")
    }

    func testReconcileMovesAnUnavailableAdminRouteToOverview() {
        var navigation = AppShellNavigation(mode: ModeCatalog.operate, destinationID: "settings")

        navigation.reconcile(with: ModeCatalog.modes(for: nil))

        XCTAssertEqual(navigation.modeID, "overview")
        XCTAssertEqual(navigation.destinationID, "dashboard")
    }

    @MainActor
    func testRestoringEpisodePlaybackUsesItsDefinitionOwnedDestination() async {
        let router = PrismediaAppRouter()
        let seasonID = UUID(uuidString: "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa")!
        let episode = EntityThumbnail(
            id: UUID(uuidString: "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb")!,
            kind: .videoEpisode,
            title: "Episode Two",
            parentEntityID: seasonID,
            parentKind: .videoSeason
        )
        let episodeLink = EntityLink(thumbnail: episode, intent: .playback)

        await router.restoreVideoPlayback(episodeLink)

        XCTAssertEqual(router.selectedTab, .destination("videos"))
        XCTAssertEqual(router.path(for: "videos"), [episodeLink])
    }

    @MainActor
    func testAppRouterNavigatesBackWithinOnlyTheRequestedDestinationStack() {
        let router = PrismediaAppRouter(
            initialMode: ModeCatalog.video,
            initialDestinationID: "movies"
        )
        let first = EntityLink(entityID: UUID(), kind: .movie)
        let second = EntityLink(entityID: UUID(), kind: .movie)
        let untouched = EntityLink(entityID: UUID(), kind: .video)
        router.setPath([first, second], for: "movies")
        router.setPath([untouched], for: "videos")

        XCTAssertTrue(router.navigateBack(in: "movies"))

        XCTAssertEqual(router.path(for: "movies"), [first])
        XCTAssertEqual(router.path(for: "videos"), [untouched])
    }

    @MainActor
    func testOnlyAPageThatNeedsTheWholeDisplayHidesTheSidebar() {
        struct Page: PrismediaPage { let needsWholeDisplay: Bool }
        let router = PrismediaAppRouter(
            initialMode: ModeCatalog.overview, initialDestinationID: PrismediaAppRouter.favoritesPathID)

        router.open(page: Page(needsWholeDisplay: false))
        XCTAssertFalse(router.needsWholeDisplay)
        router.open(page: Page(needsWholeDisplay: true))
        XCTAssertTrue(router.needsWholeDisplay)

        // A page above it shows the sidebar again, and so does another page in its place.
        router.open(page: Page(needsWholeDisplay: false))
        XCTAssertFalse(router.needsWholeDisplay)
        router.navigateBack(in: PrismediaAppRouter.favoritesPathID)
        XCTAssertTrue(router.needsWholeDisplay)
        router.navigateBack(in: PrismediaAppRouter.favoritesPathID)
        router.open(page: Page(needsWholeDisplay: false))
        XCTAssertFalse(router.needsWholeDisplay)
    }

    @MainActor
    func testLinkedBookOpensInNativeBookDestinationFromRequest() throws {
        let request = try XCTUnwrap(ModeCatalog.manage.destination(id: "request"))
        let router = PrismediaAppRouter(
            initialMode: ModeCatalog.manage,
            initialDestinationID: request.id
        )
        let book = EntityLink(entityID: UUID(), kind: .book)

        router.openLinkedEntity(book)
        router.openLinkedEntity(book)

        XCTAssertEqual(router.selectedTab, .destination("books"))
        XCTAssertEqual(router.path(for: "books"), [book])
        XCTAssertTrue(router.path(for: request.id).isEmpty)
    }

    @MainActor
    func testReselectingSidebarDestinationClearsOnlyItsStack() throws {
        let router = PrismediaAppRouter(
            initialMode: ModeCatalog.video,
            initialDestinationID: "movies"
        )
        let movieLink = EntityLink(entityID: UUID(), kind: .movie)
        let staleSeriesLink = EntityLink(entityID: UUID(), kind: .videoSeries)
        router.setPath([movieLink], for: "movies")
        router.setPath([staleSeriesLink], for: "series")
        let series = try XCTUnwrap(ModeCatalog.video.destination(id: "series"))

        router.selectRoot(mode: ModeCatalog.video, destination: series)

        XCTAssertEqual(router.selectedTab, .destination("series"))
        XCTAssertEqual(router.path(for: "series"), [staleSeriesLink])
        XCTAssertEqual(router.path(for: "movies"), [movieLink])
        XCTAssertEqual(router.rootNavigationRevision, 0)

        router.selectRoot(mode: ModeCatalog.video, destination: series)

        XCTAssertTrue(router.path(for: "series").isEmpty)
        XCTAssertEqual(router.rootNavigationRevision, 1)
    }

    @MainActor
    func testFavoritesUseOneMixedPathForKindGridsAndEntityDetails() throws {
        let router = PrismediaAppRouter(
            initialMode: ModeCatalog.overview,
            initialDestinationID: PrismediaAppRouter.favoritesPathID
        )
        var path = NavigationPath()
        path.append(try XCTUnwrap(FavoritesCatalog.sections.first))
        router.setPagePath(path, for: PrismediaAppRouter.favoritesPathID)

        router.open(
            entity: EntityThumbnail(id: UUID(), kind: .video, title: "Favorite Video")
        )

        XCTAssertEqual(router.favoritesPath.count, 2)
        XCTAssertTrue(router.path(for: PrismediaAppRouter.favoritesPathID).isEmpty)
        XCTAssertTrue(router.navigateBack(in: PrismediaAppRouter.favoritesPathID))
        XCTAssertEqual(router.favoritesPath.count, 1)
    }

    @MainActor
    func testAppRouterKeepsSearchFiltersAcrossSearchDetailNavigation() {
        let router = PrismediaAppRouter(initialSearchSelected: true)
        let filters = SearchHubFilterState(
            selectedKinds: [.movie, .video],
            minimumRating: 4,
            dateFrom: Date(timeIntervalSince1970: 1_735_689_600)
        )
        router.searchText = "matrix"
        router.searchFilters = filters

        router.open(entity: EntityThumbnail(id: UUID(), kind: .movie, title: "The Matrix"))
        _ = router.navigateBack(in: PrismediaAppRouter.searchPathID)

        XCTAssertEqual(router.searchText, "matrix")
        XCTAssertEqual(router.searchFilters, filters)
    }

    @MainActor
    func testResetRemovesAllAccountNavigationAndSearchState() {
        let router = PrismediaAppRouter(
            initialMode: ModeCatalog.video,
            initialDestinationID: "movies",
            initialSearchSelected: true
        )
        router.searchText = "private search"
        router.searchFilters = SearchHubFilterState(selectedKinds: [.movie])
        router.setPath([EntityLink(entityID: UUID(), kind: .movie)], for: "movies")
        router.onWillOpenEntity = {}

        router.reset()

        XCTAssertEqual(router.navigation.modeID, "overview")
        XCTAssertEqual(router.navigation.destinationID, "dashboard")
        XCTAssertEqual(router.selectedTab, .destination("dashboard"))
        XCTAssertEqual(router.searchText, "")
        XCTAssertEqual(router.searchFilters, SearchHubFilterState())
        XCTAssertTrue(router.path(for: "movies").isEmpty)
        XCTAssertNil(router.onWillOpenEntity)
    }

    @MainActor
    func testAppRouterPerformsSynchronousPlaybackHandoffBeforeOpeningEntity() {
        let router = PrismediaAppRouter(initialMode: ModeCatalog.video, initialDestinationID: "movies")
        let entity = EntityThumbnail(id: UUID(), kind: .movie, title: "Arrival")
        var pathWasEmptyDuringHandoff = false
        router.onWillOpenEntity = {
            pathWasEmptyDuringHandoff = router.path(for: "movies").isEmpty
        }

        router.open(entity: entity)

        XCTAssertTrue(pathWasEmptyDuringHandoff)
        XCTAssertEqual(router.path(for: "movies"), [EntityLink(thumbnail: entity)])
    }

    @MainActor
    func testAppRouterCarriesImageSequenceWithoutChangingDestinationIdentity() {
        let router = PrismediaAppRouter(initialMode: ModeCatalog.images, initialDestinationID: "images")
        let first = EntityThumbnail(id: UUID(), kind: .image, title: "First")
        let second = EntityThumbnail(id: UUID(), kind: .image, title: "Second")
        let sequence = EntityMediaSequence(items: [first, second])

        router.open(entity: second, within: sequence)

        XCTAssertEqual(router.path(for: "images").last?.entityID, second.id)
        XCTAssertEqual(router.path(for: "images").last?.mediaSequence, sequence)
        XCTAssertTrue(router.needsWholeDisplay)
        XCTAssertTrue(router.navigateBack(in: "images"))
        XCTAssertFalse(router.needsWholeDisplay)
    }

    @MainActor
    func testImageViewerRouteSessionPreservesSelectionAcrossMetadataRoundTrip() throws {
        let first = EntityThumbnail(id: UUID(), kind: .image, title: "First")
        let second = EntityThumbnail(id: UUID(), kind: .image, title: "Second")
        let third = EntityThumbnail(id: UUID(), kind: .image, title: "Third")
        let routeLink = EntityLink(
            thumbnail: first,
            mediaSequence: EntityMediaSequence(items: [first, second, third])
        )
        let session = try XCTUnwrap(
            EntityImageViewerRouteSessionFactory.make(for: routeLink, sequenceLoader: nil)
        )
        session.select(third.id)

        var path = [routeLink]
        path.append(EntityLink(thumbnail: try XCTUnwrap(session.currentItem), intent: .metadata))
        _ = path.popLast()

        XCTAssertEqual(path, [routeLink])
        XCTAssertEqual(session.currentEntityID, third.id)
        XCTAssertEqual(session.currentItem, third)

        // A shell swap reconstructs the viewer from the same path, unlike a fresh tap.
        let restored = EntityImageViewerRouteSessionFactory.make(for: path[0], sequenceLoader: nil)
        XCTAssertEqual(restored?.currentItem, third)
        let fresh = EntityLink(thumbnail: first, mediaSequence: routeLink.mediaSequence)
        XCTAssertEqual(EntityImageViewerRouteSessionFactory.make(for: fresh, sequenceLoader: nil)?.currentItem, first)
    }

    func testEntityDeepLinksParseEveryGeneratedDetailTemplate() throws {
        let entityID = UUID(uuidString: "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee")!
        let parentID = UUID(uuidString: "11111111-2222-3333-4444-555555555555")!
        let definitions = generatedEntityKindDefinitions.values
            .filter { $0.navigation?.detailPathTemplate != nil }

        for definition in definitions {
            let navigation = try XCTUnwrap(definition.navigation)
            let template = try XCTUnwrap(navigation.detailPathTemplate)
            let path =
                template
                .replacingOccurrences(of: "{parentId}", with: parentID.uuidString)
                .replacingOccurrences(of: "{id}", with: entityID.uuidString)
            let link = try XCTUnwrap(
                PrismediaEntityDeepLink.link(from: URL(string: "https://media.example\(path)")!)
            )

            XCTAssertEqual(link.entityID, entityID, "\(definition.kind.rawValue) child id")
            XCTAssertEqual(
                link.kind,
                definition.kind == .videoEpisode ? .video : definition.kind
            )
            XCTAssertEqual(link.parentEntityID, template.contains("{parentId}") ? parentID : nil)
            XCTAssertEqual(
                link.parentKind,
                template.contains("{parentId}") ? navigation.requiredAncestorKind : nil
            )
        }
    }

    func testGeneratedEntityDefinitionsOwnManualAcquisitionPolicy() throws {
        let uploadableKinds = Set(
            generatedEntityKindDefinitions.values
                .filter(\.manualAcquisition.supportsUpload)
                .map(\.kind)
        )
        let replaceableKinds = Set(
            generatedEntityKindDefinitions.values
                .filter(\.manualAcquisition.supportsReplacement)
                .map(\.kind)
        )

        XCTAssertEqual(uploadableKinds, [.audioLibrary, .book, .comicInstallment, .movie, .video, .videoEpisode, .videoSeason])
        XCTAssertEqual(replaceableKinds, [.audioLibrary, .book, .comicInstallment, .movie, .video, .videoEpisode])
        XCTAssertTrue(replaceableKinds.isSubset(of: uploadableKinds))
    }

    func testDeepLinkTimeStartsPlaybackThere() throws {
        let id = UUID(uuidString: "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee")!
        let web = try XCTUnwrap(PrismediaEntityDeepLink.link(from: URL(string: "https://media.example/videos/\(id.uuidString)?t=55")!))
        let native = try XCTUnwrap(PrismediaEntityDeepLink.link(from: URL(string: "prismedia://entity?kind=video&id=\(id.uuidString)&t=12.5")!))

        XCTAssertEqual(web.intent, .playback)
        XCTAssertEqual(web.startSeconds, 55)
        XCTAssertEqual(native.startSeconds, 12.5)
        XCTAssertNil(PrismediaEntityDeepLink.link(from: URL(string: "https://media.example/videos/\(id.uuidString)?t=-3")!)?.startSeconds)
    }

    func testEntityDeepLinksKeepCanonicalAndLegacyFormsDistinct() throws {
        let id = UUID(uuidString: "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee")!
        let parentID = UUID(uuidString: "11111111-2222-3333-4444-555555555555")!
        let custom = try XCTUnwrap(
            PrismediaEntityDeepLink.link(
                from: URL(string: "prismedia://entity/image/\(id.uuidString)")!
            )
        )
        let audio = try XCTUnwrap(
            PrismediaEntityDeepLink.link(
                from: URL(string: "https://media.example/audio/\(id.uuidString)")!
            )
        )
        let season = try XCTUnwrap(
            PrismediaEntityDeepLink.link(
                from: URL(string: "https://media.example/series/\(parentID.uuidString)/seasons/\(id.uuidString)")!
            )
        )
        let volume = try XCTUnwrap(
            PrismediaEntityDeepLink.link(
                from: URL(string: "https://media.example/books/\(parentID.uuidString)/volumes/\(id.uuidString)")!
            )
        )
        let chapter = try XCTUnwrap(
            PrismediaEntityDeepLink.link(
                from: URL(string: "https://media.example/books/\(parentID.uuidString)/chapters/\(id.uuidString)")!
            )
        )
        let legacyAlbum = try XCTUnwrap(
            PrismediaEntityDeepLink.link(
                from: URL(string: "https://media.example/albums/\(id.uuidString)?intent=play")!
            )
        )

        XCTAssertEqual(custom, EntityLink(entityID: id, kind: .image))
        XCTAssertEqual(audio, EntityLink(entityID: id, kind: .audioLibrary))
        XCTAssertEqual(
            season,
            EntityLink(entityID: id, kind: .videoSeason, parentEntityID: parentID, parentKind: .videoSeries)
        )
        XCTAssertEqual(
            volume,
            EntityLink(entityID: id, kind: .bookVolume, parentEntityID: parentID, parentKind: .book)
        )
        XCTAssertEqual(
            chapter,
            EntityLink(entityID: id, kind: .bookChapter, parentEntityID: parentID, parentKind: .book)
        )
        XCTAssertEqual(legacyAlbum, EntityLink(entityID: id, kind: .audioLibrary, intent: .playback))
        XCTAssertNil(PrismediaEntityDeepLink.link(from: URL(string: "javascript:alert(1)")!))
    }
}
