import XCTest

@testable import PrismediaCore

final class SearchPinServiceTests: XCTestCase {
    private func service(_ loader: MockHTTPDataLoader) -> SearchPinService {
        SearchPinService(client: PrismediaAPIClient(
            serverURL: URL(string: "https://media.example.test")!, accessToken: "token", loader: loader
        ))
    }

    func testCreationMatchesWebCriteriaAndTVPreviewOnlyNarrowsScope() async throws {
        let root = RequestLibraryRoot(id: UUID(), label: "Library")
        let tag = EntityThumbnail(id: UUID(), kind: .tag, title: "Tag")
        let status = PrismediaContractCodes.EntityListStatus.unwatched
        let response = """
            {"id":"\(UUID())","name":"Weekend","criteria":{
                "query":"","kinds":["\(EntityKind.movie.rawValue)","\(EntityKind.book.rawValue)"],
                "status":"\(status)","ratingMin":4,"favorite":true,"organized":false,
                "libraryRootId":"\(root.id)","durationMaxSeconds":7200,"relationIds":["\(tag.id)"]
            }}
            """
        let loader = MockHTTPDataLoader(responses: [.json(response, statusCode: 201), .json(#"{"items":[]}"#)])
        let service = service(loader)
        let filters = SearchHubFilterState(
            selectedKinds: [.book, .movie], minimumRating: 4, status: status,
            favorite: true, organized: false, durationMaxSeconds: 7200, libraryRoot: root, relations: [tag]
        )
        let pin = try await service.create(name: " Weekend ", query: "", filters: filters)
        XCTAssertEqual(pin.criteria, try SearchPinCriteria(query: "", filters: filters))
        let request = try XCTUnwrap(loader.requests.first)
        XCTAssertEqual(request.url?.path, "/api/search-pins")
        let body = try XCTUnwrap(request.httpBody)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
        XCTAssertEqual(object["name"] as? String, "Weekend")
        let scope = try XCTUnwrap(object["criteria"] as? [String: Any])
        XCTAssertEqual(scope["libraryRootId"] as? String, root.id.uuidString)
        XCTAssertEqual(scope["relationIds"] as? [String], [tag.id.uuidString])
        XCTAssertEqual(scope["organized"] as? Bool, false)

        _ = try await service.preview(pin, allowedKinds: [.movie, .video], requiringSource: true)
        let url = try XCTUnwrap(loader.requests.last?.url)
        let items = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems)
        func value(_ key: String) -> String? { items.first(where: { $0.name == key })?.value }
        XCTAssertEqual(value("kind"), EntityKind.movie.rawValue)
        XCTAssertEqual(value("hasFile"), "true")
        XCTAssertEqual(value("limit"), "12")
        XCTAssertEqual(value("organized"), "false")
        XCTAssertEqual(value("libraryRootId"), root.id.uuidString.lowercased())
        XCTAssertEqual(value("relationIds"), tag.id.uuidString.lowercased())
        XCTAssertEqual(value("status"), status)
        XCTAssertEqual(value("durationMaxSeconds"), "7200")
    }

    func testUnavailableAndDisjointFiltersCannotBecomeUnrestrictedSearches() async throws {
        let loader = MockHTTPDataLoader(responses: [.json(#"{"items":[]}"#)])
        let service = service(loader)
        let tag = EntityThumbnail(id: UUID(), kind: .tag, title: "Tag")
        let filters = SearchHubFilterState(selectedKinds: [.movie], hasFile: false, relations: [tag])
        let pin = SearchPin(id: UUID(), name: "Missing", criteria: try SearchPinCriteria(query: "", filters: filters))
        let books = try await service.preview(pin, allowedKinds: [.book])
        let playable = try await service.preview(pin, requiringSource: true)
        XCTAssertTrue(books.isEmpty && playable.isEmpty && loader.requests.isEmpty)
        do {
            _ = try await service.resolve(pin)
            XCTFail("A missing tag must not silently broaden the saved search.")
        } catch SearchPinError.unavailableSelection {}
        XCTAssertThrowsError(try SearchPinCriteria(query: "search", filters: .init(dateFrom: Date())))
    }
}
