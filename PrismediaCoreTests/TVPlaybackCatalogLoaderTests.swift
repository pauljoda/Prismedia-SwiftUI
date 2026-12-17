import XCTest

@testable import PrismediaCore

final class TVPlaybackCatalogLoaderTests: XCTestCase {
    func testSearchProfilesFilterLinkedMediaInsteadOfRequiringProfileFiles() async throws {
        let profiles = TVAppCatalog.searchSections.dropFirst()
        XCTAssertEqual(profiles.compactMap { $0.query?.kind }, [.person, .studio, .tag])
        let transport = MockHTTPDataLoader(responses: profiles.map { _ in
            .json(#"{"items":[],"nextCursor":null,"totalCount":0}"#)
        })
        let loader = TVPlaybackCatalogLoader(
            client: PrismediaAPIClient(
                serverURL: URL(string: "https://media.example.test")!, accessToken: "token", loader: transport))
        for profile in profiles {
            let query = try XCTUnwrap(profile.query)
            _ = try await loader.load(query: query, limit: 20, search: "Night", cursor: "next")
            let url = try XCTUnwrap(transport.requests.last?.url)
            let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            XCTAssertNil(items.first { $0.name == "hasFile" })
            XCTAssertEqual(items.first { $0.name == "cursor" }?.value, "next")
            let linked = try XCTUnwrap(items.first { $0.name == "linkedSourceKinds" }?.value)
            let kinds = Set(linked.components(separatedBy: ","))
            XCTAssertEqual(kinds, Set(TVPlaybackCatalogPolicy.relatedKinds.map(\.rawValue)))
            XCTAssertTrue(kinds.contains(EntityKind.movie.rawValue))
            XCTAssertFalse(kinds.contains(EntityKind.image.rawValue))
            XCTAssertFalse(kinds.contains(EntityKind.book.rawValue))
        }
    }

    func testTVMoviePagingRequiresFilesWithoutChangingSharedQueries() async throws {
        let transport = MockHTTPDataLoader(responses: [.json(#"{"items":[],"nextCursor":null,"totalCount":0}"#)])
        let loader = TVPlaybackCatalogLoader(
            client: PrismediaAPIClient(
                serverURL: URL(string: "https://media.example.test")!, accessToken: "token", loader: transport))
        let query = EntityListQuery(kind: .movie, hasFile: false)
        _ = try await loader.load(query: query, limit: 20, search: "Film", cursor: "next")
        let url = try XCTUnwrap(transport.requests.first?.url)
        let values = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        XCTAssertEqual(values.first { $0.name == "hasFile" }?.value, "true")
        XCTAssertEqual(values.first { $0.name == "cursor" }?.value, "next")
        XCTAssertEqual(query.hasFile, false)
    }

    func testCollectionsUsePlayableMembershipBeforePagingAndCounting() async throws {
        let emptyID = "11111111-1111-1111-1111-111111111111"
        let readyID = "22222222-2222-2222-2222-222222222222"
        let transport = MockHTTPDataLoader(responses: [
            .json(
                """
                {"items":[{"id":"\(emptyID)","kind":"collection","title":"Pending"}],"nextCursor":"next","totalCount":2}
                """),
            .json(
                #"{"items":[{"entity":{"id":"33333333-3333-3333-3333-333333333333","kind":"movie","title":"Pending","hasSourceMedia":false}}]}"#
            ),
            .json(
                """
                {"items":[{"id":"\(readyID)","kind":"collection","title":"Ready"}],"nextCursor":null,"totalCount":2}
                """),
            .json(
                #"{"items":[{"entity":{"id":"44444444-4444-4444-4444-444444444444","kind":"movie","title":"Ready","hasSourceMedia":true}}]}"#
            ),
        ])
        let loader = TVPlaybackCatalogLoader(
            client: PrismediaAPIClient(
                serverURL: URL(string: "https://media.example.test")!, accessToken: "token", loader: transport))
        let page = try await loader.load(query: EntityListQuery(kind: .collection), limit: 1, search: nil, cursor: nil)
        XCTAssertEqual(page.items.map(\.id), [UUID(uuidString: readyID)!])
        XCTAssertEqual(page.totalCount, 1)
        XCTAssertNil(page.nextCursor)
        XCTAssertEqual(transport.requests.count, 4)
    }

    func testPlaylistsRequirePlayableMusicButAcceptMixedCollections() async throws {
        let movie = UUID()
        let mix = UUID()
        let transport = MockHTTPDataLoader(responses: [
            .json("""
                {"items":[{"id":"\(movie)","kind":"collection","title":"Film"},
                          {"id":"\(mix)","kind":"collection","title":"Mix"}],"totalCount":2}
                """),
            .json("""
                {"items":[{"entity":{"id":"\(UUID())","kind":"movie","title":"Film","hasSourceMedia":true}},
                          {"entity":{"id":"\(UUID())","kind":"audio-track","title":"Missing","hasSourceMedia":false}}]}
                """),
            .json("""
                {"items":[{"entity":{"id":"\(UUID())","kind":"movie","title":"Film","hasSourceMedia":true}},
                          {"entity":{"id":"\(UUID())","kind":"audio-track","title":"Song","hasSourceMedia":true}}]}
                """),
        ])
        let loader = TVPlaybackCatalogLoader(
            client: PrismediaAPIClient(
                serverURL: URL(string: "https://media.example.test")!, accessToken: "token", loader: transport),
            playlistsOnly: true)
        let page = try await loader.load(query: EntityListQuery(kind: .collection), limit: 1, search: nil, cursor: nil)
        XCTAssertEqual(page.items.map(\.id), [mix])
        XCTAssertEqual(page.totalCount, 1)
        XCTAssertEqual(EntityDestinationPolicy.style(for: .collection, on: .tvOS, intent: .audioCollection), .nativeAudioCollection)
        XCTAssertEqual(EntityDestinationPolicy.style(for: .collection, on: .tvOS), .standard)
    }

    func testMusicCanBeBrowsedAndSearchedWithoutEnteringVideoShelves() throws {
        let kinds: Set<EntityKind> = [.audioLibrary, .audioTrack, .musicArtist]
        let search = try XCTUnwrap(TVAppCatalog.tabs.first { $0.id == "search" }?.query)
        XCTAssertEqual(Set(TVAppCatalog.musicSections.compactMap { $0.query?.kind }), kinds.union([.collection]))
        XCTAssertTrue(kinds.isSubset(of: search.kinds))
        for kind in kinds {
            let item = EntityThumbnail(id: UUID(), kind: kind, title: "Available", hasSourceMedia: true)
            XCTAssertTrue(TVPlaybackCatalogPolicy.accepts(item))
            XCTAssertFalse(TVPlaybackCatalogPolicy.accepts(EntityThumbnail(id: UUID(), kind: kind, title: "Missing")))
            XCTAssertFalse(TVAppCatalog.homeShelves.contains { $0.accepts(item) })
        }
    }

    func testTVExposesGalleriesButNotPersonalPhotos() throws {
        let search = try XCTUnwrap(TVAppCatalog.tabs.first { $0.id == "search" }?.query)
        XCTAssertTrue(search.kinds.contains(.gallery))
        XCTAssertFalse(search.kinds.contains(.image))
        XCTAssertTrue(TVAppCatalog.tabs.contains { $0.query?.kind == .gallery })
        XCTAssertFalse(TVAppCatalog.tabs.contains { $0.id == "photos" || $0.query?.kind == .image })

        let images = EntityListQuery(kind: .image)
        let personal = EntityThumbnail(id: UUID(), kind: .image, title: "Personal", hasSourceMedia: true)
        let member = EntityThumbnail(
            id: UUID(), kind: .image, title: "Gallery member", parentKind: .gallery, hasSourceMedia: true)
        XCTAssertFalse(TVPlaybackCatalogPolicy.accepts(personal, in: images))
        XCTAssertFalse(TVPlaybackCatalogPolicy.accepts(member))
        XCTAssertTrue(TVPlaybackCatalogPolicy.accepts(member, in: images))
        XCTAssertTrue(TVPlaybackCatalogPolicy.accepts(
            EntityThumbnail(id: UUID(), kind: .gallery, title: "Gallery", hasSourceMedia: true)))
    }

    func testTVShelvesRejectPendingAndNonVideoEntries() {
        let shelf = TVAppCatalog.homeShelves[0]
        XCTAssertTrue(TVAppCatalog.homeShelves.allSatisfy { $0.query.hasFile == true })
        XCTAssertFalse(shelf.accepts(EntityThumbnail(id: UUID(), kind: .movie, title: "Pending")))
        XCTAssertFalse(shelf.accepts(EntityThumbnail(id: UUID(), kind: .book, title: "Book", hasSourceMedia: true)))
        XCTAssertTrue(
            shelf.accepts(EntityThumbnail(id: UUID(), kind: .videoSeries, title: "Series", hasSourceMedia: true)))
    }
}
