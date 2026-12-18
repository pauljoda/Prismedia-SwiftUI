import XCTest

@testable import PrismediaCore

final class FavoritesServiceTests: XCTestCase {
    func testMixedViewsKeepActiveFiltersWhileSeparatingRatingsFromHearts() {
        var selection = FavoritesSelection()
        XCTAssertEqual(selection.query.favorite, true)
        XCTAssertEqual(selection.query.sort, PrismediaContractCodes.EntityListSort.favoritedAt)
        XCTAssertTrue(selection.query.sortDescending)
        XCTAssertTrue(selection.query.kinds.isEmpty)
        selection.kind = .movie
        selection.hasFile = false
        selection.select(.discover)
        selection.select(.rated)
        XCTAssertNil(selection.query.favorite)
        XCTAssertEqual(selection.query.ratingMin, 1)
        XCTAssertEqual(selection.query.sort, PrismediaContractCodes.EntityListSort.rating)
        XCTAssertEqual(selection.query.kind, .movie)
        XCTAssertEqual(selection.query.hasFile, false)
        selection.minimumRating = 4
        selection.select(.favorites)
        XCTAssertEqual(selection.query.ratingMin, 4)
        XCTAssertEqual(selection.query.favorite, true)
        selection.clearFilters()
        XCTAssertNil(selection.query.ratingMin)
        XCTAssertNil(selection.query.hasFile)
        XCTAssertNil(selection.query.kind)
        XCTAssertEqual(selection.query.favorite, true)
    }

    @MainActor
    func testDiscoveryUsesViewerVisibilityAndStoresHomeChoicePerServerAndAccount() async throws {
        let server = URL(string: "https://media.example.test")!
        let userID = UUID()
        let loader = MockHTTPDataLoader(responses: [
            .json("""
            {"shelves":[{"title":"Rediscover","items":[
                {"id":"\(UUID().uuidString)","kind":"movie","title":"The Snow Line","rating":5,"isFavorite":true}
            ]},{"title":"Empty","items":[]}]}
            """)
        ])
        let client = PrismediaAPIClient(serverURL: server, accessToken: "token", loader: loader)
        let suite = "discovery-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let service = PersonalDiscoveryService(loader: client, userID: userID, server: server, defaults: defaults)
        let shelves = try await service.shelves()
        XCTAssertEqual(shelves.map(\.title), ["Rediscover"])
        XCTAssertEqual(shelves.first?.items.first?.rating, 5)
        let url = try XCTUnwrap(loader.requests.first?.url)
        XCTAssertEqual(url.path, "/api/entities/personal-discovery")
        let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems
        XCTAssertEqual(query?.first(where: { $0.name == "hideNsfw" })?.value, "true")
        XCTAssertTrue(service.showsOnHome)
        service.showsOnHome = false
        XCTAssertFalse(PersonalDiscoveryService(loader: client, userID: userID, server: server, defaults: defaults).showsOnHome)
        XCTAssertTrue(PersonalDiscoveryService(loader: client, userID: UUID(), server: server, defaults: defaults).showsOnHome)
        let otherServer = URL(string: "https://other.example.test")!
        XCTAssertTrue(PersonalDiscoveryService(loader: client, userID: userID, server: otherServer, defaults: defaults).showsOnHome)
    }

    @MainActor
    func testFavoritesOverviewLoadsEveryKindInOneBoundedRequest() async {
        let book = favoriteItem(1, kind: .book, title: "Book")
        let movie = favoriteItem(2, kind: .movie, title: "Movie")
        let loader = FavoritesLoaderStub(items: [book, movie])

        let snapshot = await FavoritesService(loader: loader).load()

        XCTAssertEqual(snapshot.sections.first { $0.definition.kind == .book }?.items, [book])
        XCTAssertEqual(snapshot.sections.first { $0.definition.kind == .movie }?.items, [movie])
        let requests = await loader.requests
        XCTAssertEqual(requests.count, 1)
        XCTAssertEqual(requests.first?.query.kinds, FavoritesCatalog.kinds)
        XCTAssertEqual(requests.first?.query.favorite, true)
        XCTAssertEqual(requests.first?.limit, FavoritesCatalog.overviewLimit)
    }
}

private actor FavoritesLoaderStub: FavoritesLoading {
    struct Request: Sendable {
        let query: EntityListQuery
        let limit: Int
    }

    let items: [EntityThumbnail]
    private(set) var requests: [Request] = []

    init(items: [EntityThumbnail]) {
        self.items = items
    }

    func load(_ query: EntityListQuery, limit: Int) async throws -> EntityListResponse {
        requests.append(Request(query: query, limit: limit))
        return EntityListResponse(items: Array(items.prefix(limit)))
    }
}

private func favoriteItem(_ value: Int, kind: EntityKind, title: String) -> EntityThumbnail {
    EntityThumbnail(
        id: UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", value))!,
        kind: kind,
        title: title
    )
}
