import XCTest

@testable import PrismediaCore

final class PrismediaAPIClientTests: XCTestCase {
    private let serverURL = URL(string: "https://media.example.test")!

    private let loginResponseJSON = """
        {
          "accessToken": "opaque-session-token",
          "user": {
            "id": "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa",
            "username": "paul",
            "displayName": "Paul",
            "role": "admin",
            "allowNsfw": true,
            "canCreateLibraries": true,
            "canRequestContent": true,
            "enabled": true,
            "lastLoginAt": "2026-07-07T18:30:00.1234567+00:00",
            "createdAt": "2026-07-06T20:00:00Z",
            "updatedAt": "2026-07-07T18:30:00.1234567Z"
          }
        }
        """

    func testLoginPostsCredentialsAndDecodesSession() async throws {
        let loader = MockHTTPDataLoader(responses: [.json(loginResponseJSON)])
        let client = PrismediaAPIClient(serverURL: serverURL, loader: loader)

        let response = try await client.login(
            username: "paul",
            password: "hunter22",
            device: ClientDeviceInfo(client: "Prismedia iOS", deviceName: "Test iPhone", deviceID: "device-1")
        )

        XCTAssertEqual(response.accessToken, "opaque-session-token")
        XCTAssertEqual(response.user.username, "paul")
        XCTAssertEqual(response.user.role, .admin)
        XCTAssertTrue(response.user.isAdmin)
        XCTAssertNotNil(response.user.lastLoginAt, "fractional-second .NET timestamps must decode")

        let request = try XCTUnwrap(loader.requests.first)
        XCTAssertEqual(request.url?.absoluteString, "https://media.example.test/api/auth/login")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))

        let body = try JSONSerialization.jsonObject(with: XCTUnwrap(request.httpBody)) as? [String: Any]
        XCTAssertEqual(body?["username"] as? String, "paul")
        XCTAssertEqual(body?["password"] as? String, "hunter22")
        XCTAssertEqual(body?["client"] as? String, "Prismedia iOS")
        XCTAssertEqual(body?["deviceName"] as? String, "Test iPhone")
        XCTAssertEqual(body?["deviceId"] as? String, "device-1")
    }

    func testAuthenticatedRequestsSendBearerToken() async throws {
        let loader = MockHTTPDataLoader(responses: [.json(loginResponseJSON)])
        let client = PrismediaAPIClient(serverURL: serverURL, loader: loader)
            .authenticated(with: "opaque-session-token")

        _ = try? await client.currentUser()

        let request = try XCTUnwrap(loader.requests.first)
        XCTAssertEqual(request.url?.absoluteString, "https://media.example.test/api/auth/me")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer opaque-session-token")
    }

    func testMetadataProtectionKeepsKnownLocksWhenServerAddsNewFields() async throws {
        let id = UUID()
        let loader = MockHTTPDataLoader(responses: [
            .json("""
                [
                  {"field":"title","isLocked":true,"revision":"4"},
                  {"field":"description","isLocked":false},
                  {"field":"futureField","isLocked":true}
                ]
                """)
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, loader: loader)
        let fields = try await client.metadataFieldProtection(id: id)
        XCTAssertEqual(loader.requests.first?.url?.path, "/api/entities/\(id.uuidString.lowercased())/metadata-fields")
        XCTAssertEqual(MetadataReviewField.protectedFields(in: fields), [.title])
    }

    func testListEntitiesBuildsWebParityQuery() async throws {
        let loader = MockHTTPDataLoader(responses: [
            .json(
                """
                { "items": [], "nextCursor": null, "totalCount": "0" }
                """)
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, loader: loader)
            .authenticated(with: "token")

        let query = EntityListQuery(
            kind: .book,
            sort: PrismediaContractCodes.EntityListSort.dateAdded,
            seed: 42,
            favorite: true,
            organized: false,
            ratingMin: 2,
            ratingMax: 4,
            unrated: false,
            status: "in-progress",
            bookType: "book,novel",
            bookFormat: "pdf",
            nsfw: true,
            hasFile: false,
            engaged: true,
            orphaned: false,
            wanted: true,
            acquisitionStatus: AcquisitionStatus(rawValue: "downloading"),
            cursor: "next/page+2"
        )
        let response = try await client.listEntities(query, limit: 48, search: "ronin")

        XCTAssertEqual(response.totalCount, 0, "string-typed totalCount must decode")

        let url = try XCTUnwrap(loader.requests.first?.url)
        let request = try XCTUnwrap(loader.requests.first)
        XCTAssertEqual(request.cachePolicy, .reloadIgnoringLocalCacheData)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Cache-Control"), "no-cache")
        let components = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
        XCTAssertEqual(components.path, "/api/entities")

        let items = Dictionary(uniqueKeysWithValues: (components.queryItems ?? []).map { ($0.name, $0.value) })
        XCTAssertEqual(items["kind"], "book")
        XCTAssertEqual(items["sort"], PrismediaContractCodes.EntityListSort.dateAdded)
        XCTAssertEqual(items["sortDirection"], PrismediaContractCodes.EntitySortDirection.ascending)
        XCTAssertEqual(items["seed"], "42")
        XCTAssertEqual(items["favorite"], "true")
        XCTAssertEqual(items["organized"], "false")
        XCTAssertEqual(items["ratingMin"], "2")
        XCTAssertEqual(items["ratingMax"], "4")
        XCTAssertEqual(items["unrated"], "false")
        XCTAssertEqual(items["status"], "in-progress")
        XCTAssertEqual(items["bookType"], "book,novel")
        XCTAssertEqual(items["bookFormat"], "pdf")
        XCTAssertEqual(items["hasFile"], "false")
        XCTAssertEqual(items["engaged"], "true")
        XCTAssertEqual(items["orphaned"], "false")
        XCTAssertEqual(items["wanted"], "true")
        XCTAssertEqual(items["acquisitionStatus"], "downloading")
        XCTAssertEqual(items["query"], "ronin")
        XCTAssertEqual(items["cursor"], "next/page+2")
        XCTAssertEqual(items["limit"], "48")
        XCTAssertEqual(items["hideNsfw"], "true")
        XCTAssertEqual(items["nsfw"], "false")
    }

    func testListEntityShelfUsesCompactCountFreeEndpoint() async throws {
        let loader = MockHTTPDataLoader(responses: [
            .json(#"{"items":[],"nextCursor":null}"#)
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)

        let response = try await client.listEntityShelf(
            EntityListQuery(
                kinds: [.book, .movie],
                sort: PrismediaContractCodes.EntityListSort.lastActive,
                sortDescending: true,
                favorite: true
            ),
            limit: 40
        )

        XCTAssertEqual(response.items, [])
        XCTAssertEqual(response.totalCount, 0)
        let request = try XCTUnwrap(loader.requests.first)
        XCTAssertEqual(request.url?.path, "/api/entities/shelf")
        XCTAssertEqual(queryItem("kind", in: request), "book,movie")
        XCTAssertEqual(queryItem("favorite", in: request), "true")
        XCTAssertEqual(queryItem("limit", in: request), "40")
    }

    func testListAllEntitiesFollowsEachCursorAndReturnsTheCompleteLibrary() async throws {
        let firstID = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
        let secondID = UUID(uuidString: "22222222-2222-2222-2222-222222222222")!
        let loader = MockHTTPDataLoader(responses: [
            .json(
                #"{"items":[{"id":"\#(firstID)","kind":"audio-track","title":"First"}],"nextCursor":"page-2","totalCount":2}"#
            ),
            .json(
                #"{"items":[{"id":"\#(secondID)","kind":"audio-track","title":"Second"}],"nextCursor":null,"totalCount":2}"#
            ),
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)

        let tracks = try await client.listAllEntities(EntityListQuery(kind: .audioTrack), pageSize: 250)

        XCTAssertEqual(tracks.map(\.id), [firstID, secondID])
        XCTAssertEqual(loader.requests.count, 2)
        XCTAssertNil(queryItem("cursor", in: loader.requests[0]))
        XCTAssertEqual(queryItem("cursor", in: loader.requests[1]), "page-2")
        XCTAssertTrue(loader.requests.allSatisfy { queryItem("limit", in: $0) == "250" })
    }

    func testListAllEntitiesStopsWhenTheServerRepeatsACursor() async throws {
        let trackID = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
        let loader = MockHTTPDataLoader(responses: [
            .json(
                #"{"items":[{"id":"\#(trackID)","kind":"audio-track","title":"First"}],"nextCursor":"stuck","totalCount":1}"#
            ),
            .json(
                #"{"items":[{"id":"\#(trackID)","kind":"audio-track","title":"First"}],"nextCursor":"stuck","totalCount":1}"#
            ),
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)

        let tracks = try await client.listAllEntities(EntityListQuery(kind: .audioTrack))

        XCTAssertEqual(tracks.map(\.id), [trackID])
        XCTAssertEqual(loader.requests.count, 2)
    }

    func testListQueryOnlyUsesExplicitNsfwFilterWhenPrivacyAllowsIt() {
        let query = EntityListQuery(nsfw: true, hideNsfw: false)
        let items = Dictionary(
            uniqueKeysWithValues: query.queryItems(limit: 10, search: nil).map { ($0.name, $0.value) }
        )

        XCTAssertEqual(items["hideNsfw"], "false")
        XCTAssertEqual(items["nsfw"], "true")
    }

    func testFetchEntityUsesSharedDetailEndpointAndVisibilityQuery() async throws {
        let entityID = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
        let loader = MockHTTPDataLoader(responses: [
            .json(
                """
                {
                  "id": "\(entityID.uuidString)",
                  "kind": "audio-track",
                  "title": "Native Track",
                  "parentEntityId": null,
                  "sortOrder": null,
                  "capabilities": [],
                  "childrenByKind": [],
                  "relationships": []
                }
                """)
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, loader: loader)
            .allowingNsfwContent(true)
            .authenticated(with: "token")

        let detail = try await client.fetchEntity(id: entityID)

        XCTAssertEqual(detail.id, entityID)
        XCTAssertEqual(detail.kind, .audioTrack)
        let request = try XCTUnwrap(loader.requests.first)
        XCTAssertEqual(request.url?.path, "/api/entities/\(entityID.uuidString.lowercased())")
        XCTAssertEqual(
            URLComponents(url: try XCTUnwrap(request.url), resolvingAgainstBaseURL: false)?
                .queryItems?.first(where: { $0.name == "hideNsfw" })?.value,
            "false"
        )
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer token")
    }

    func testFetchEntityUsesCanonicalDetailEndpointForEveryEntityKind() async throws {
        let cases: [(id: UUID, kind: EntityKind)] = [
            (UUID(uuidString: "29bfc229-2c44-4db4-ae9d-7842c6735d2c")!, .book),
            (UUID(uuidString: "7e72cc70-b6c6-441a-8218-867accf82075")!, .movie),
            (UUID(uuidString: "bcae3577-63df-44f8-896b-08f9c44c9c46")!, .videoSeries),
        ]
        let loader = MockHTTPDataLoader(responses: [
            .json(
                """
                {
                  "id": "\(cases[0].id.uuidString)",
                  "kind": "\(cases[0].kind.rawValue)",
                  "title": "A Game of Thrones",
                  "hasSourceMedia": true,
                  "capabilities": [],
                  "childrenByKind": [],
                  "relationships": []
                }
                """),
            .json(entityDetailJSON(id: cases[1].id, kind: cases[1].kind.rawValue, rating: nil)),
            .json(entityDetailJSON(id: cases[2].id, kind: cases[2].kind.rawValue, rating: nil)),
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, loader: loader)
            .allowingNsfwContent(true)
            .authenticated(with: "token")

        for item in cases {
            let detail = try await client.fetchEntity(id: item.id)
            XCTAssertEqual(detail.kind, item.kind)
        }

        XCTAssertEqual(
            loader.requests.map { $0.url?.path },
            cases.map { "/api/entities/\($0.id.uuidString.lowercased())" }
        )
        XCTAssertTrue(loader.requests.allSatisfy { queryItem("hideNsfw", in: $0) == "false" })
    }

    func testEntityCapabilitiesDecodeKindSpecificMetadata() async throws {
        let movieID = UUID(uuidString: "7e72cc70-b6c6-441a-8218-867accf82075")!
        let seriesID = UUID(uuidString: "bcae3577-63df-44f8-896b-08f9c44c9c46")!
        let personID = UUID(uuidString: "97bea9e6-c1cb-4c0a-8ab3-d77b822e581a")!
        let loader = MockHTTPDataLoader(responses: [
            .json(creditDetailJSON(id: movieID, kind: "movie", personID: personID, character: "Louise Banks")),
            .json(
                creditDetailJSON(id: seriesID, kind: "video-series", personID: personID, character: "Rebecca Welton")),
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, loader: loader)
            .authenticated(with: "token")

        let movie = try await client.fetchEntity(id: movieID)
        let series = try await client.fetchEntity(id: seriesID)

        XCTAssertEqual(movie.creditMetadata.first?.character, "Louise Banks")
        XCTAssertEqual(series.creditMetadata.first?.character, "Rebecca Welton")
        XCTAssertEqual(
            loader.requests.map { $0.url?.path },
            [
                "/api/entities/\(movieID.uuidString.lowercased())",
                "/api/entities/\(seriesID.uuidString.lowercased())",
            ]
        )
    }

    func testUpdateEntityRatingPatchesTheSharedRatingEndpoint() async throws {
        let entityID = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
        let loader = MockHTTPDataLoader(responses: [.json(entityDetailJSON(id: entityID, rating: 4))])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)

        let detail = try await client.updateEntityRating(id: entityID, value: 4)

        XCTAssertEqual(detail.id, entityID)
        let request = try XCTUnwrap(loader.requests.first)
        XCTAssertEqual(request.url?.path, "/api/entities/\(entityID.uuidString.lowercased())/rating")
        XCTAssertEqual(request.httpMethod, "PATCH")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer token")
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(request.httpBody)) as? [String: Any])
        XCTAssertEqual(body["value"] as? Int, 4)
    }

    func testUpdateEntityFlagsSendsExplicitNullableFlagFields() async throws {
        let entityID = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
        let loader = MockHTTPDataLoader(responses: [.json(entityDetailJSON(id: entityID, rating: nil))])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)

        _ = try await client.updateEntityFlags(
            id: entityID,
            isFavorite: true,
            isNsfw: nil,
            isOrganized: nil
        )

        let request = try XCTUnwrap(loader.requests.first)
        XCTAssertEqual(request.url?.path, "/api/entities/\(entityID.uuidString.lowercased())/flags")
        XCTAssertEqual(request.httpMethod, "PATCH")
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(request.httpBody)) as? [String: Any])
        XCTAssertEqual(body["isFavorite"] as? Bool, true)
        XCTAssertTrue(body["isNsfw"] is NSNull)
        XCTAssertTrue(body["isOrganized"] is NSNull)
    }

    func testUpdateReadingProgressPatchesTheOwningBookWithExactPWAContract() async throws {
        let bookID = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
        let chapterID = UUID(uuidString: "22222222-2222-2222-2222-222222222222")!
        let loader = MockHTTPDataLoader(responses: [.json(entityDetailJSON(id: bookID, rating: nil))])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)

        _ = try await client.updateEntityProgress(
            id: bookID,
            request: EntityProgressUpdateRequest(
                currentEntityID: chapterID,
                unit: .page,
                index: 4,
                total: 20,
                mode: .webtoon,
                completed: nil,
                reset: false,
                location: nil,
                activitySeconds: 17.5,
                activityKind: .reading
            )
        )

        let request = try XCTUnwrap(loader.requests.first)
        XCTAssertEqual(request.url?.path, "/api/entities/\(bookID.uuidString.lowercased())/progress")
        XCTAssertEqual(request.httpMethod, "PATCH")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer token")
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(request.httpBody)) as? [String: Any])
        XCTAssertEqual(body["currentEntityId"] as? String, chapterID.uuidString)
        XCTAssertEqual(body["unit"] as? String, "page")
        XCTAssertEqual(body["index"] as? Int, 4)
        XCTAssertEqual(body["total"] as? Int, 20)
        XCTAssertEqual(body["mode"] as? String, "webtoon")
        XCTAssertTrue(body["completed"] is NSNull)
        XCTAssertEqual(body["reset"] as? Bool, false)
        XCTAssertTrue(body["location"] is NSNull)
        XCTAssertEqual(body["activitySeconds"] as? Double, 17.5)
        XCTAssertEqual(body["activityKind"] as? String, "reading")
    }

    func testReportEntityProgressRequestsMinimalResponse() async throws {
        let bookID = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
        let loader = MockHTTPDataLoader(responses: [.json("", statusCode: 204)])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)

        try await client.reportEntityProgress(
            id: bookID,
            request: EntityProgressUpdateRequest(
                currentEntityID: bookID,
                unit: .cfi,
                index: 3_856,
                total: 10_000,
                mode: .paged,
                completed: nil,
                location: "Text/C24.xhtml#prismedia-progress=0.25"
            )
        )

        let request = try XCTUnwrap(loader.requests.first)
        XCTAssertEqual(request.url?.path, "/api/entities/\(bookID.uuidString.lowercased())/progress")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Prefer"), "return=minimal")
    }

    func testVideoPlaybackReportsUseNativeSessionEndpointsAndExactProgress() async throws {
        let videoID = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
        let loader = MockHTTPDataLoader(responses: [
            .json("", statusCode: 204),
            .json("", statusCode: 204),
            .json("", statusCode: 204),
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)
        let report = VideoPlaybackReport(
            entityID: videoID,
            sessionID: "play-session",
            positionSeconds: 12.345,
            durationSeconds: 98.7,
            completed: false,
            activitySeconds: 10,
            utcOffsetMinutes: -300
        )

        try await client.reportVideoPlayback(.started, report: report)
        try await client.reportVideoPlayback(.progress, report: report)
        try await client.reportVideoPlayback(.stopped, report: report)

        XCTAssertEqual(
            loader.requests.compactMap(\.url?.path),
            [
                "/api/playback/sessions/start",
                "/api/playback/sessions/progress",
                "/api/playback/sessions/stop",
            ]
        )
        for request in loader.requests {
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer token")
            let body = try XCTUnwrap(
                JSONSerialization.jsonObject(with: XCTUnwrap(request.httpBody)) as? [String: Any]
            )
            XCTAssertEqual(body["entityId"] as? String, videoID.uuidString)
            XCTAssertEqual(body["sessionId"] as? String, "play-session")
            XCTAssertEqual(body["positionSeconds"] as? Double, 12.345)
            XCTAssertEqual(body["durationSeconds"] as? Double, 98.7)
            XCTAssertEqual(body["completed"] as? Bool, false)
            XCTAssertEqual(body["activitySeconds"] as? Double, 10)
            XCTAssertEqual(body["utcOffsetMinutes"] as? Int, -300)
        }
    }

    func testEntityPageSourceUsesAuthenticatedFileEndpoint() async throws {
        let pageID = UUID(uuidString: "33333333-3333-3333-3333-333333333333")!
        let bytes = Data([0x89, 0x50, 0x4e, 0x47])
        let loader = MockHTTPDataLoader(responses: [.data(bytes)])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)

        let result = try await client.entitySourceData(id: pageID)

        XCTAssertEqual(result, bytes)
        let request = try XCTUnwrap(loader.requests.first)
        XCTAssertEqual(request.url?.path, "/api/entities/\(pageID.uuidString.lowercased())/files/source")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer token")
    }

    func testEntityReaderUsesGenericManifestAndOrdinalPageEndpoints() async throws {
        let entityID = UUID(uuidString: "44444444-4444-4444-4444-444444444444")!
        let bytes = Data([0x89, 0x50, 0x4e, 0x47])
        let loader = MockHTTPDataLoader(responses: [
            .json(
                """
                {
                  "entityId": "\(entityID)",
                  "direction": "right-to-left",
                  "defaultMode": "paged",
                  "coverOrdinal": 0,
                  "pages": [{
                    "ordinal": 0,
                    "mimeType": "image/png",
                    "width": 1200,
                    "height": 1800,
                    "pageType": "front-cover",
                    "isDoublePage": false,
                    "checksum": "abc123"
                  }]
                }
                """),
            .data(bytes),
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)

        let manifest = try await client.entityReaderManifest(id: entityID)
        let page = try await client.entityReaderPageData(id: entityID, ordinal: 0)

        XCTAssertEqual(manifest.entityID, entityID)
        XCTAssertEqual(manifest.direction, .rightToLeft)
        XCTAssertEqual(manifest.pages.first?.pageType, .frontCover)
        XCTAssertEqual(page, bytes)
        XCTAssertEqual(
            loader.requests.map(\.url?.path),
            [
                "/api/entities/\(entityID.uuidString.lowercased())/reader-manifest",
                "/api/entities/\(entityID.uuidString.lowercased())/reader-pages/0",
            ]
        )
        XCTAssertTrue(
            loader.requests.allSatisfy {
                $0.value(forHTTPHeaderField: "Authorization") == "Bearer token"
            }
        )
    }

    func testFetchEntityThumbnailsBatchesParentArtistResolution() async throws {
        let artistID = UUID(uuidString: "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa")!
        let loader = MockHTTPDataLoader(responses: [
            .json(
                """
                {"items":[{"id":"\(artistID)","kind":"music-artist","title":"Imagine Dragons"}]}
                """)
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)

        let artists = try await client.fetchEntityThumbnails(ids: [artistID])

        XCTAssertEqual(artists.map(\.title), ["Imagine Dragons"])
        let request = try XCTUnwrap(loader.requests.first)
        XCTAssertEqual(request.url?.path, "/api/entities/thumbnails")
        XCTAssertEqual(request.httpMethod, "POST")
        let body = try JSONSerialization.jsonObject(with: XCTUnwrap(request.httpBody)) as? [String: Any]
        XCTAssertEqual(body?["ids"] as? [String], [artistID.uuidString])
    }

    func testFetchEntityChildrenPostsParentsAndDecodesGroups() async throws {
        let albumID = UUID(uuidString: "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa")!
        let trackID = UUID(uuidString: "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb")!
        let loader = MockHTTPDataLoader(responses: [
            .json(
                #"{"groups":[{"parentId":"\#(albumID)","items":[{"id":"\#(trackID)","kind":"audio-track","title":"Track"}]}]}"#
            )
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)

        let groups = try await client.fetchEntityChildren(parentIDs: [albumID, albumID])

        XCTAssertEqual(groups.map(\.parentId), [albumID])
        XCTAssertEqual(groups.first?.items.map(\.id), [trackID])
        let request = try XCTUnwrap(loader.requests.first)
        XCTAssertEqual(request.url?.path, "/api/entities/children")
        XCTAssertEqual(request.httpMethod, "POST")
        let body = try JSONSerialization.jsonObject(with: XCTUnwrap(request.httpBody)) as? [String: Any]
        XCTAssertEqual(body?["parentIds"] as? [String], [albumID.uuidString])
    }

    func testListsCollectionsAndAddsEntityUsingExistingCollectionItemsEndpoint() async throws {
        let collectionID = UUID(uuidString: "cccccccc-cccc-cccc-cccc-cccccccccccc")!
        let albumID = UUID(uuidString: "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb")!
        let loader = MockHTTPDataLoader(responses: [
            .json(#"{"items":[{"id":"\#(collectionID)","kind":"collection","title":"Road Trip"}],"totalCount":1}"#),
            .json(#"{"count":1}"#),
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)

        let collections = try await client.listCollections()
        let count = try await client.addToCollection(
            collectionID: collectionID,
            items: [CollectionEntityReference(entityType: .audioLibrary, entityID: albumID)]
        )

        XCTAssertEqual(collections.items.map(\.title), ["Road Trip"])
        XCTAssertEqual(count, 1)
        XCTAssertEqual(loader.requests[0].url?.path, "/api/collections")
        XCTAssertEqual(loader.requests[1].url?.path, "/api/collections/\(collectionID.uuidString.lowercased())/items")
        XCTAssertEqual(loader.requests[1].httpMethod, "POST")
        let body = try JSONSerialization.jsonObject(with: XCTUnwrap(loader.requests[1].httpBody)) as? [String: Any]
        let items = body?["items"] as? [[String: Any]]
        XCTAssertEqual(items?.first?["entityType"] as? String, "audio-library")
        XCTAssertEqual(items?.first?["entityId"] as? String, albumID.uuidString)
    }

    func testCreatesManualCollectionAndDecodesTheCreatedCard() async throws {
        let collectionID = UUID(uuidString: "cccccccc-cccc-cccc-cccc-cccccccccccc")!
        let loader = MockHTTPDataLoader(responses: [
            .json(
                #"{"id":"\#(collectionID)","kind":"collection","title":"Road Trip","capabilities":[]}"#,
                statusCode: 201
            )
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)

        let collection = try await client.createCollection(
            title: "Road Trip",
            description: nil,
            isNsfw: false,
            isShared: true
        )

        XCTAssertEqual(collection.id, collectionID)
        XCTAssertEqual(collection.kind, .collection)
        let request = try XCTUnwrap(loader.requests.first)
        XCTAssertEqual(request.url?.path, "/api/collections")
        XCTAssertEqual(request.httpMethod, "POST")
        let body = try JSONSerialization.jsonObject(with: XCTUnwrap(request.httpBody)) as? [String: Any]
        XCTAssertEqual(body?["title"] as? String, "Road Trip")
        XCTAssertEqual(body?["mode"] as? String, "manual")
        XCTAssertEqual(body?["isNsfw"] as? Bool, false)
        XCTAssertEqual(body?["isShared"] as? Bool, true)
        XCTAssertNil(body?["description"])
        XCTAssertNil(body?["ruleTreeJson"])
    }

    func testLoadsOnlyServerApprovedAddableCollectionOptions() async throws {
        let sharedCollectionID = UUID(uuidString: "cccccccc-cccc-cccc-cccc-cccccccccccc")!
        let loader = MockHTTPDataLoader(responses: [
            .json(#"{"items":[{"id":"\#(sharedCollectionID)","title":"Shared Picks"}]}"#),
            .json(#"{"items":[{"id":"\#(sharedCollectionID)","kind":"collection","title":"Shared Picks"}]}"#),
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)

        let collections = try await client.fetchAddableCollections()

        XCTAssertEqual(collections.map(\.id), [sharedCollectionID])
        XCTAssertEqual(collections.map(\.title), ["Shared Picks"])
        XCTAssertEqual(loader.requests[0].url?.path, "/api/collections/membership-options")
        XCTAssertEqual(loader.requests[1].url?.path, "/api/entities/thumbnails")
        let body = try JSONSerialization.jsonObject(with: XCTUnwrap(loader.requests[1].httpBody)) as? [String: Any]
        XCTAssertEqual(body?["ids"] as? [String], [sharedCollectionID.uuidString])
    }

    func testRemovesOneCollectionMembershipUsingTheServerItemIdentifier() async throws {
        let collectionID = UUID(uuidString: "cccccccc-cccc-cccc-cccc-cccccccccccc")!
        let itemID = UUID(uuidString: "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb")!
        let loader = MockHTTPDataLoader(responses: [.json(#"{"count":1}"#)])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)

        let removed = try await client.removeCollectionItem(
            collectionID: collectionID,
            itemID: itemID
        )

        XCTAssertTrue(removed)
        let request = try XCTUnwrap(loader.requests.first)
        XCTAssertEqual(
            request.url?.path,
            "/api/collections/\(collectionID.uuidString.lowercased())/items/remove"
        )
        XCTAssertEqual(request.httpMethod, "POST")
        let body = try JSONSerialization.jsonObject(with: XCTUnwrap(request.httpBody)) as? [String: Any]
        XCTAssertEqual(body?["itemIds"] as? [String], [itemID.uuidString])
    }

    func testRemovesWantedPlaceholderThroughDurableRequestEndpoint() async throws {
        let entityID = UUID(uuidString: "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa")!
        let loader = MockHTTPDataLoader(responses: [
            .json(#"{"removed":1,"failures":[]}"#)
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)

        let response = try await client.removeWanted(entityID: entityID)

        XCTAssertEqual(response.removed, 1)
        let request = try XCTUnwrap(loader.requests.first)
        XCTAssertEqual(request.url?.path, "/api/requests/remove-wanted")
        XCTAssertEqual(request.httpMethod, "POST")
        let body = try JSONSerialization.jsonObject(with: XCTUnwrap(request.httpBody)) as? [String: Any]
        XCTAssertEqual(body?["entityIds"] as? [String], [entityID.uuidString])
    }

    func testFetchCollectionItemsDecodesMixedEntitiesInServerOrderAndAppliesVisibility() async throws {
        let collectionID = UUID(uuidString: "cccccccc-cccc-cccc-cccc-cccccccccccc")!
        let movieID = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
        let seriesID = UUID(uuidString: "22222222-2222-2222-2222-222222222222")!
        let bookID = UUID(uuidString: "33333333-3333-3333-3333-333333333333")!
        let trackID = UUID(uuidString: "44444444-4444-4444-4444-444444444444")!
        let galleryID = UUID(uuidString: "55555555-5555-5555-5555-555555555555")!
        let loader = MockHTTPDataLoader(responses: [
            .json(
                """
                {
                  "items": [
                    {
                      "id": "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa",
                      "collectionId": "\(collectionID.uuidString)",
                      "entityType": "movie",
                      "entityId": "\(movieID.uuidString)",
                      "source": "manual",
                      "sortOrder": 50,
                      "addedAt": "2026-07-11T12:00:00Z",
                      "entity": { "id": "\(movieID.uuidString)", "kind": "movie", "title": "First" }
                    },
                    {
                      "id": "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb",
                      "collectionId": "\(collectionID.uuidString)",
                      "entityType": "video-series",
                      "entityId": "\(seriesID.uuidString)",
                      "source": "dynamic",
                      "sortOrder": 1,
                      "addedAt": "2026-07-10T12:00:00Z",
                      "entity": { "id": "\(seriesID.uuidString)", "kind": "video-series", "title": "Second" }
                    },
                    {
                      "entity": { "id": "\(bookID.uuidString)", "kind": "book", "title": "Third" }
                    },
                    {
                      "entity": { "id": "\(trackID.uuidString)", "kind": "audio-track", "title": "Fourth" }
                    },
                    {
                      "entity": { "id": "\(galleryID.uuidString)", "kind": "gallery", "title": "Fifth" }
                    }
                  ]
                }
                """)
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)

        let items = try await client.fetchCollectionItems(collectionID: collectionID)

        XCTAssertEqual(items.map(\.id), [movieID, seriesID, bookID, trackID, galleryID])
        XCTAssertEqual(items.map(\.kind), [.movie, .videoSeries, .book, .audioTrack, .gallery])
        XCTAssertEqual(items.map(\.title), ["First", "Second", "Third", "Fourth", "Fifth"])
        let request = try XCTUnwrap(loader.requests.first)
        XCTAssertEqual(
            request.url?.path,
            "/api/collections/\(collectionID.uuidString.lowercased())/items"
        )
        XCTAssertEqual(queryItem("hideNsfw", in: request), "true")
        XCTAssertEqual(request.httpMethod, "GET")
    }

    func testListEntitiesCanExplicitlyIncludeNsfwContent() async throws {
        let loader = MockHTTPDataLoader(responses: [
            .json(#"{"items":[],"nextCursor":null,"totalCount":0}"#)
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, loader: loader)
            .allowingNsfwContent(true)
            .authenticated(with: "token")

        _ = try await client.listEntities(EntityListQuery())

        let url = try XCTUnwrap(loader.requests.first?.url)
        let components = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
        let items = Dictionary(uniqueKeysWithValues: (components.queryItems ?? []).map { ($0.name, $0.value) })
        XCTAssertEqual(items["hideNsfw"], "false")
        XCTAssertFalse(items.keys.contains("nsfw"), "Opting in must include both SFW and NSFW results.")
    }

    func testDefaultClientForcesSafeFilteringEvenWhenACallerRequestsNsfwContent() async throws {
        let loader = MockHTTPDataLoader(responses: [
            .json(#"{"items":[],"nextCursor":null,"totalCount":0}"#)
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)

        _ = try await client.listEntities(EntityListQuery(nsfw: true, hideNsfw: false))

        let request = try XCTUnwrap(loader.requests.first)
        XCTAssertEqual(queryItem("hideNsfw", in: request), "true")
        XCTAssertEqual(queryItem("nsfw", in: request), "false")
    }

    func testAllowedNsfwPreferenceAppliesToEveryVisibilityAwareRequest() async throws {
        let entityID = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
        let loader = MockHTTPDataLoader(responses: [
            .json(#"{"items":[],"nextCursor":null,"totalCount":0}"#),
            .json(entityDetailJSON(id: entityID, rating: nil)),
            .json(#"{"items":[]}"#),
            .json(#"{"groups":[]}"#),
            .json(#"{"items":[],"nextCursor":null,"totalCount":0}"#),
            .json(
                """
                {
                  "from": "2026-01-01T00:00:00Z",
                  "to": "2026-01-02T00:00:00Z",
                  "totalEvents": 0,
                  "accessedCount": 0,
                  "completedCount": 0,
                  "skippedCount": 0,
                  "distinctEntityCount": 0,
                  "activeSeconds": 0,
                  "viewingSeconds": 0,
                  "readingSeconds": 0,
                  "listeningSeconds": 0,
                  "topEntities": [],
                  "recentEvents": [],
                  "dailyEvents": [],
                  "kindBreakdown": [],
                  "rhythm": []
                }
                """),
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)
            .allowingNsfwContent(true)

        _ = try await client.listEntities(EntityListQuery())
        _ = try await client.fetchEntity(id: entityID)
        _ = try await client.fetchEntityThumbnails(ids: [entityID])
        _ = try await client.fetchEntityChildren(parentIDs: [entityID])
        _ = try await client.listCollections()
        _ = try await client.fetchConsumptionStatistics(
            ConsumptionStatisticsQuery(
                from: Date(timeIntervalSince1970: 1_767_225_600),
                to: Date(timeIntervalSince1970: 1_767_312_000)
            )
        )

        XCTAssertEqual(loader.requests.count, 6)
        XCTAssertTrue(loader.requests.allSatisfy { queryItem("hideNsfw", in: $0) == "false" })
        XCTAssertNil(queryItem("nsfw", in: loader.requests[0]))
    }

    func testAuthenticatedClientCopiesObserveLiveNsfwPreferenceChanges() {
        let configured = PrismediaAPIClient(serverURL: serverURL)
            .allowingNsfwContent(false)
        let authenticated = configured.authenticated(with: "token")

        configured.updateNsfwContentPreference(true)

        XCTAssertTrue(configured.allowsNsfwContent)
        XCTAssertTrue(authenticated.allowsNsfwContent)
    }

    func testInvalidCredentialsProducesActionableError() async {
        let loader = MockHTTPDataLoader(responses: [
            .json(
                """
                { "code": "invalid_credentials", "message": "Invalid username or password." }
                """, statusCode: 401)
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, loader: loader)

        do {
            _ = try await client.login(username: "paul", password: "wrong")
            XCTFail("Expected login to reject invalid credentials.")
        } catch {
            XCTAssertEqual(error.localizedDescription, "Invalid username or password.")
            XCTAssertTrue((error as? PrismediaAPIError)?.isAuthenticationFailure == true)
        }
    }

    func testRateLimitProducesActionableError() async {
        let loader = MockHTTPDataLoader(responses: [
            .json(
                """
                { "code": "auth_rate_limited", "message": "Too many attempts." }
                """, statusCode: 429)
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, loader: loader)

        do {
            _ = try await client.login(username: "paul", password: "pw")
            XCTFail("Expected login to surface rate limiting.")
        } catch {
            XCTAssertEqual(
                error.localizedDescription,
                "Too many sign-in attempts. Wait a couple of minutes and try again."
            )
        }
    }

    func testRedirectToSSOProducesProxyAuthError() async {
        let loader = MockHTTPDataLoader(responses: [
            .htmlRedirect("https://auth.example.test/?rd=https%3A%2F%2Fmedia.example.test%2Fapi%2Fauth%2Fme")
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, loader: loader)
            .authenticated(with: "token")

        do {
            _ = try await client.currentUser()
            XCTFail("Expected proxy sign-in redirects to be rejected.")
        } catch {
            XCTAssertEqual(
                error.localizedDescription,
                "The Prismedia API was redirected to a sign-in page before the request reached the server. Bypass proxy SSO for /api/* or use a direct server URL."
            )
        }
    }

    func testAssetURLIsPublicAndTokenURLCarriesNativeAccessToken() {
        let client = PrismediaAPIClient(serverURL: serverURL, loader: MockHTTPDataLoader(responses: []))
            .authenticated(with: "opaque-session-token")

        XCTAssertEqual(
            client.assetURL(for: "/assets/videos/1/thumb.jpg")?.absoluteString,
            "https://media.example.test/assets/videos/1/thumb.jpg"
        )

        XCTAssertEqual(
            client.tokenAuthenticatedURL(for: "/api/playback/videos/1/hls/master.m3u8")?.absoluteString,
            "https://media.example.test/api/playback/videos/1/hls/master.m3u8?access_token=opaque-session-token"
        )
    }

    func testCrossOriginMediaURLsNeverReceiveSessionCredentials() async throws {
        let loader = MockHTTPDataLoader(responses: [.data(Data())])
        let client = PrismediaAPIClient(serverURL: serverURL, loader: loader)
            .authenticated(with: "opaque-session-token")
        let externalURL = "https://cdn.example.test/trickplay/index.vtt?variant=small"

        XCTAssertEqual(client.tokenAuthenticatedURL(for: externalURL)?.absoluteString, externalURL)
        XCTAssertEqual(client.authenticatedMediaURL(for: externalURL)?.absoluteString, externalURL)

        _ = try await client.mediaData(for: externalURL)
        let request = try XCTUnwrap(loader.requests.first)
        XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
        XCTAssertNil(
            URLComponents(url: try XCTUnwrap(request.url), resolvingAgainstBaseURL: false)?
                .queryItems?.first(where: { $0.name == "access_token" })
        )
    }

    func testAudioStreamURLUsesTheNativeEndpointAndSessionToken() throws {
        let trackID = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
        let client = PrismediaAPIClient(serverURL: serverURL, loader: MockHTTPDataLoader(responses: []))
            .authenticated(with: "opaque-session-token")

        let url = try XCTUnwrap(client.audioStreamURL(for: trackID))

        XCTAssertEqual(url.path, "/api/audio-stream/\(trackID.uuidString.lowercased())")
        XCTAssertEqual(
            URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first(where: { $0.name == "access_token" })?.value,
            "opaque-session-token"
        )
    }

    func testVideoPlaybackNegotiationAdvertisesAppleNativeCapabilities() async throws {
        let videoID = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
        let loader = MockHTTPDataLoader(responses: [
            .json(
                """
                {
                  "sessionId":"session-1",
                  "source":{
                    "id":"source-1","container":"mkv","durationSeconds":5400,
                    "method":"remux",
                    "url":"/api/playback/videos/\(videoID)/hls/v/remux/stream.m3u8",
                    "supportsTranscoding":true,
                    "streams":[
                      {
                        "index":0,"type":"Video","codec":"hevc","isDefault":true,
                        "width":3840,"height":2160,"averageFrameRate":23.976,
                        "videoRangeType":"DOVI","colorTransfer":"smpte2084","dvProfile":8
                      },
                      {"index":1,"type":"Audio","codec":"truehd","isDefault":true}
                    ],
                    "transcoding":{"container":"mp4","videoCodec":"hevc","audioCodec":"aac","isVideoDirect":true,"isAudioDirect":false}
                  }
                }
                """)
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)

        let plan = try await client.negotiateVideoPlayback(videoID: videoID)

        XCTAssertEqual(plan.delivery, .remux)
        XCTAssertEqual(plan.url.path, "/api/playback/videos/\(videoID)/hls/v/remux/stream.m3u8")
        XCTAssertEqual(plan.sourceContainer, "mkv")
        XCTAssertEqual(plan.httpHeaders["Authorization"], "Bearer token")
        XCTAssertEqual(plan.diagnostics?.sourceContainer, "mkv")
        XCTAssertEqual(plan.diagnostics?.sourceVideoCodec, "hevc")
        XCTAssertEqual(plan.diagnostics?.sourceAudioCodec, "truehd")
        XCTAssertEqual(plan.diagnostics?.outputVideoCodec, "hevc")
        XCTAssertEqual(plan.diagnostics?.outputAudioCodec, "aac")
        XCTAssertEqual(plan.displayMetadata?.dynamicRange, .dolbyVision)
        XCTAssertEqual(plan.displayMetadata?.frameRate, 23.976)
        XCTAssertEqual(plan.displayMetadata?.width, 3_840)
        XCTAssertEqual(plan.displayMetadata?.height, 2_160)
        XCTAssertEqual(plan.displayMetadata?.dolbyVisionProfile, 8)
        let request = try XCTUnwrap(loader.requests.first)
        XCTAssertEqual(
            request.url?.path,
            "/api/playback/videos/\(videoID.uuidString.lowercased())/plan"
        )
        XCTAssertEqual(request.httpMethod, "POST")
        let body = try XCTUnwrap(
            JSONSerialization.jsonObject(with: XCTUnwrap(request.httpBody)) as? [String: Any]
        )
        XCTAssertEqual(body["enableDirectPlay"] as? Bool, true)
        XCTAssertEqual(body["enableDirectStream"] as? Bool, true)
        XCTAssertEqual(body["enableTranscoding"] as? Bool, true)
        let profile = try XCTUnwrap(body["profile"] as? [String: Any])
        let directProfiles = try XCTUnwrap(profile["directPlayProfiles"] as? [[String: Any]])
        XCTAssertTrue(directProfiles.contains { ($0["container"] as? String)?.contains("mp4") == true })
        XCTAssertTrue(directProfiles.allSatisfy { $0["type"] as? String == PrismediaContractCodes.StreamKind.video })
    }

    func testCrossOriginTranscodePlanDoesNotForwardSessionCredentials() async throws {
        let videoID = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
        let loader = MockHTTPDataLoader(responses: [
            .json(
                """
                {
                  "sessionId":"session-1",
                  "source":{
                    "id":"source-1","container":"mp4","durationSeconds":90,
                    "method":"transcode","url":"https://cdn.example.test/hls/stream.m3u8",
                    "supportsTranscoding":true,"streams":[],
                    "transcoding":{"container":"mp4","videoCodec":"h264","audioCodec":"aac","isVideoDirect":false,"isAudioDirect":false}
                  }
                }
                """)
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)

        let plan = try await client.negotiateVideoPlayback(videoID: videoID)

        XCTAssertEqual(plan.url.absoluteString, "https://cdn.example.test/hls/stream.m3u8")
        XCTAssertTrue(plan.httpHeaders.isEmpty)
    }

    func testForcedVideoFallbackDisablesDirectAndDirectStream() async throws {
        let videoID = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
        let loader = MockHTTPDataLoader(responses: [
            .json(
                """
                {
                  "sessionId":"session-1",
                  "source":{
                    "id":"source-1","container":"mkv","durationSeconds":90,
                    "method":"transcode","url":"/api/playback/videos/\(videoID)/hls/master.m3u8",
                    "supportsTranscoding":true,"streams":[],
                    "transcoding":{"container":"ts","videoCodec":"h264","audioCodec":"aac","isVideoDirect":false,"isAudioDirect":false}
                  }
                }
                """)
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)

        let plan = try await client.negotiateVideoPlayback(videoID: videoID, forceTranscode: true)

        XCTAssertEqual(plan.delivery, .transcode)
        let body = try XCTUnwrap(
            JSONSerialization.jsonObject(with: XCTUnwrap(loader.requests[0].httpBody)) as? [String: Any]
        )
        XCTAssertEqual(body["enableDirectPlay"] as? Bool, false)
        XCTAssertEqual(body["enableDirectStream"] as? Bool, false)
    }

    func testDirectStreamFallbackDisablesDirectPlayButStillAllowsRemuxing() async throws {
        let videoID = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
        let loader = MockHTTPDataLoader(responses: [
            .json(
                """
                {
                  "sessionId":"session-1",
                  "source":{
                    "id":"source-1","container":"mkv","durationSeconds":90,
                    "method":"remux","url":"/api/playback/videos/\(videoID)/hls/v/remux/stream.m3u8",
                    "supportsTranscoding":true,"streams":[],
                    "transcoding":{"container":"mp4","videoCodec":"h264","audioCodec":"aac","isVideoDirect":true,"isAudioDirect":false}
                  }
                }
                """)
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)

        let plan = try await client.negotiateVideoPlayback(
            videoID: videoID,
            mode: .directStream
        )

        XCTAssertEqual(plan.delivery, .remux)
        let body = try XCTUnwrap(
            JSONSerialization.jsonObject(with: XCTUnwrap(loader.requests[0].httpBody)) as? [String: Any]
        )
        XCTAssertEqual(body["enableDirectPlay"] as? Bool, false)
        XCTAssertEqual(body["enableDirectStream"] as? Bool, true)
    }

    func testDirectVideoPlanUsesAuthenticatedRangeStream() async throws {
        let videoID = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
        let loader = MockHTTPDataLoader(responses: [
            .json(
                """
                {
                  "sessionId":"session-1",
                  "source":{
                    "id":"source-1","container":"mp4","durationSeconds":90,
                    "method":"direct","url":"/api/playback/videos/\(videoID)/stream",
                    "supportsTranscoding":true,"streams":[],"transcoding":null
                  }
                }
                """)
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "opaque-token", loader: loader)

        let plan = try await client.negotiateVideoPlayback(videoID: videoID)

        XCTAssertEqual(plan.delivery, .direct)
        XCTAssertEqual(plan.durationSeconds, 90)
        XCTAssertEqual(
            plan.url.path,
            "/api/playback/videos/\(videoID.uuidString.lowercased())/stream"
        )
        XCTAssertEqual(queryItem("access_token", in: URLRequest(url: plan.url)), "opaque-token")
        XCTAssertTrue(plan.requiresNativePlayabilityCheck)
    }

    func testAutomaticMatroskaPlaybackRemuxesItsBestNativeSurroundTrack() async throws {
        let videoID = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
        let loader = MockHTTPDataLoader(responses: [
            .json(
                """
                {
                  "sessionId":"direct-session",
                  "source":{
                    "id":"source-1","container":"mkv","durationSeconds":90,
                    "method":"direct","url":"/api/playback/videos/\(videoID)/stream",
                    "supportsTranscoding":true,
                    "streams":[
                      {"index":0,"type":"Video","codec":"h264","bitDepth":8,"videoRangeType":"SDR","isDefault":true},
                      {"index":1,"type":"Audio","codec":"truehd","channels":8,"language":"eng","isDefault":true},
                      {"index":2,"type":"Audio","codec":"ac3","channels":6,"language":"eng","isDefault":false},
                      {"index":3,"type":"Audio","codec":"eac3","channels":8,"language":"eng","isDefault":false}
                    ],
                    "transcoding":null
                  }
                }
                """),
            .json(
                """
                {
                  "sessionId":"remux-session",
                  "source":{
                    "id":"source-1","container":"mkv","durationSeconds":90,
                    "method":"remux","url":"/api/playback/videos/\(videoID)/hls/v/remux/stream.m3u8?audioStreamIndex=3",
                    "supportsTranscoding":true,
                    "streams":[
                      {"index":0,"type":"Video","codec":"h264","bitDepth":8,"videoRangeType":"SDR","isDefault":true},
                      {"index":1,"type":"Audio","codec":"truehd","channels":8,"language":"eng","isDefault":false},
                      {"index":2,"type":"Audio","codec":"ac3","channels":6,"language":"eng","isDefault":false},
                      {"index":3,"type":"Audio","codec":"eac3","channels":8,"language":"eng","isDefault":true}
                    ],
                    "transcoding":{
                      "container":"mp4","videoCodec":"h264","audioCodec":"eac3",
                      "isVideoDirect":true,"isAudioDirect":true
                    }
                  }
                }
                """),
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)

        let plan = try await client.negotiateVideoPlayback(videoID: videoID)

        XCTAssertEqual(loader.requests.count, 2)
        let replacementBody = try XCTUnwrap(
            JSONSerialization.jsonObject(with: XCTUnwrap(loader.requests.last?.httpBody))
                as? [String: Any]
        )
        XCTAssertEqual(replacementBody["enableDirectPlay"] as? Bool, false)
        XCTAssertEqual(replacementBody["enableDirectStream"] as? Bool, true)
        XCTAssertEqual(replacementBody["audioStreamIndex"] as? Int, 3)
        XCTAssertEqual(plan.delivery, .remux)
        XCTAssertEqual(plan.renderer, .native)
        XCTAssertEqual(plan.diagnostics?.outputAudioCodec, "eac3")
        XCTAssertEqual(plan.audioStreams.first(where: \.isSelected)?.index, 3)
    }

    func testDolbyVisionProfileFiveMatroskaStaysOnOriginalDirectStream() async throws {
        let videoID = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
        let loader = MockHTTPDataLoader(responses: [
            .json(
                """
                {
                  "sessionId":"direct-session",
                  "source":{
                    "id":"source-1","container":"mkv","durationSeconds":90,
                    "method":"direct","url":"/api/playback/videos/\(videoID)/stream",
                    "supportsTranscoding":true,
                    "streams":[
                      {
                        "index":0,"type":"Video","codec":"hevc","bitDepth":10,
                        "videoRangeType":"DOVI","dvProfile":5,"isDefault":true
                      },
                      {
                        "index":1,"type":"Audio","codec":"truehd","channels":8,
                        "language":"eng","isDefault":true
                      },
                      {
                        "index":2,"type":"Audio","codec":"ac3","channels":6,
                        "language":"eng","isDefault":false
                      }
                    ],
                    "transcoding":null
                  }
                }
                """)
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)

        let plan = try await client.negotiateVideoPlayback(videoID: videoID)

        XCTAssertEqual(loader.requests.count, 1)
        XCTAssertEqual(plan.delivery, .direct)
        XCTAssertEqual(plan.displayMetadata?.dolbyVisionProfile, 5)
        XCTAssertEqual(plan.diagnostics?.outputVideoCodec, "hevc")
        XCTAssertEqual(plan.diagnostics?.outputAudioCodec, "truehd")
    }

    func testSelectingAudioStreamIsSentToNegotiationAndDirectStreamURL() async throws {
        let videoID = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
        let loader = MockHTTPDataLoader(responses: [
            .json(
                """
                {
                  "sessionId":"session-1",
                  "source":{
                    "id":"source-1","container":"mkv","durationSeconds":90,
                    "method":"remux",
                    "url":"/api/playback/videos/11111111-1111-1111-1111-111111111111/hls/v/remux/stream.m3u8?audioStreamIndex=3",
                    "supportsTranscoding":true,"streams":[],
                    "transcoding":{"container":"mp4","isVideoDirect":true,"isAudioDirect":false,"videoCodec":"hevc","audioCodec":"aac"}
                  }
                }
                """)
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)

        let plan = try await client.negotiateVideoPlayback(
            videoID: videoID,
            forceTranscode: false,
            audioStreamIndex: 3
        )

        let body =
            try JSONSerialization.jsonObject(
                with: XCTUnwrap(loader.requests.first?.httpBody)
            ) as? [String: Any]
        XCTAssertEqual(body?["audioStreamIndex"] as? Int, 3)
        XCTAssertEqual(body?["enableDirectPlay"] as? Bool, false)
        XCTAssertEqual(body?["enableDirectStream"] as? Bool, true)
        XCTAssertEqual(plan.delivery, .remux)
        XCTAssertEqual(queryItem("audioStreamIndex", in: URLRequest(url: plan.url)), "3")
    }

    func testRecordCompletedConsumptionUsesSharedEntityEventEndpoint() async throws {
        let trackID = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
        let loader = MockHTTPDataLoader(responses: [
            .json(
                """
                {
                  "id": "\(trackID.uuidString)",
                  "kind": "audio-track",
                  "title": "Played Track",
                  "parentEntityId": null,
                  "sortOrder": 1,
                  "hasSourceMedia": true,
                  "capabilities": [],
                  "childrenByKind": [],
                  "relationships": []
                }
                """)
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, loader: loader)
            .authenticated(with: "token")

        try await client.recordEntityConsumptionEvent(
            id: trackID,
            kind: .completed,
            positionSeconds: 180,
            durationSeconds: 180
        )

        let request = try XCTUnwrap(loader.requests.first)
        XCTAssertEqual(
            request.url?.path,
            "/api/entities/\(trackID.uuidString.lowercased())/consumption/events"
        )
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer token")
    }

    func testUpdateAudiobookProgressPatchesTheOwningBook() async throws {
        let bookID = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
        let loader = MockHTTPDataLoader(responses: [.json(entityDetailJSON(id: bookID, rating: nil))])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)

        try await client.updateEntityConsumption(
            id: bookID,
            positionSeconds: 3_725,
            activitySeconds: 15,
            completed: false
        )

        let request = try XCTUnwrap(loader.requests.first)
        XCTAssertEqual(request.url?.path, "/api/entities/\(bookID.uuidString.lowercased())/consumption")
        XCTAssertEqual(request.httpMethod, "PATCH")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer token")
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(request.httpBody)) as? [String: Any])
        XCTAssertEqual(body["positionSeconds"] as? Double, 3_725)
        XCTAssertEqual(body["activitySeconds"] as? Double, 15)
        XCTAssertEqual(body["completed"] as? Bool, false)
        XCTAssertNotNil(body["utcOffsetMinutes"] as? Int)
    }

    func testRecordSkippedPlaybackEventUsesEntityHistoryEndpointAndSyncFields() async throws {
        let trackID = UUID(uuidString: "33333333-3333-3333-3333-333333333333")!
        let loader = MockHTTPDataLoader(responses: [.json(entityDetailJSON(id: trackID, rating: nil))])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)

        try await client.recordEntityConsumptionEvent(
            id: trackID,
            kind: .skipped,
            positionSeconds: 4,
            durationSeconds: 181,
            sessionID: "native-session"
        )

        let request = try XCTUnwrap(loader.requests.first)
        XCTAssertEqual(
            request.url?.path,
            "/api/entities/\(trackID.uuidString.lowercased())/consumption/events"
        )
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer token")
        let body = try XCTUnwrap(
            JSONSerialization.jsonObject(with: XCTUnwrap(request.httpBody)) as? [String: Any]
        )
        XCTAssertEqual(body["kind"] as? String, "skipped")
        XCTAssertEqual(body["positionSeconds"] as? Double, 4)
        XCTAssertEqual(body["durationSeconds"] as? Double, 181)
        XCTAssertEqual(body["sessionId"] as? String, "native-session")
    }

    func testLogoutPostsToAuthLogout() async throws {
        let loader = MockHTTPDataLoader(responses: [.json("", statusCode: 204)])
        let client = PrismediaAPIClient(serverURL: serverURL, loader: loader)
            .authenticated(with: "token")

        try await client.logout()

        let request = try XCTUnwrap(loader.requests.first)
        XCTAssertEqual(request.url?.absoluteString, "https://media.example.test/api/auth/logout")
        XCTAssertEqual(request.httpMethod, "POST")
    }

    @MainActor
    func testHistoryPagesUseEventIdentityAndFreshProgress() async throws {
        let title = UUID()
        let first = UUID()
        let second = UUID()
        func event(_ id: UUID) -> String {
            """
            {"id":"\(id)","entityId":"\(title)","entityTitle":"A&B","entityKind":"movie",
             "kind":"accessed","occurredAt":"2026-01-01T00:00:00Z","positionSeconds":10}
            """
        }
        let thumbnails = """
        {"items":[{"id":"\(title)","kind":"movie","title":"A&B","resumeSeconds":420}]}
        """
        let loader = MockHTTPDataLoader(responses: [
            .json("""
                {"items":[\(event(first))],"hasMore":true}
                """),
            .json(thumbnails),
            .json("""
                {"items":[\(event(first)),\(event(second))],"hasMore":false}
                """),
            .json(#"{"items":[]}"#)
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)
        let service = PersonalActivityService(loader: PrismediaConsumptionStatisticsLoader(client: client))
        let window = DateInterval(start: Date(timeIntervalSince1970: 1_767_225_600), duration: 86_400)
        let selection = ActivitySelection(section: .history, search: " A&B ", media: .movie, event: .accessed, day: window)
        var page = try await service.load(selection)
        let more = try await service.load(selection, after: page)
        page.append(more)

        XCTAssertEqual(page.entries.map(\.id), [first, second])
        XCTAssertEqual(page.entries.first?.item.resumeSeconds, 420)
        XCTAssertEqual(page.entries.first?.event?.positionSeconds, 10)
        XCTAssertEqual(page.entries.last?.detailOnly, true)
        XCTAssertEqual(page.entries.last?.item.title, "A&B")
        XCTAssertFalse(page.hasMore)
        let request = loader.requests[2]
        XCTAssertEqual(request.url?.path, "/api/consumption/history")
        XCTAssertEqual(queryItem("offset", in: request), "1")
        XCTAssertEqual(queryItem("q", in: request), "A&B")
        XCTAssertEqual(queryItem("eventKind", in: request), "accessed")
        XCTAssertEqual(queryItem("kind", in: request), "movie")
        XCTAssertEqual(queryItem("from", in: request), window.start.ISO8601Format())
        XCTAssertEqual(queryItem("to", in: request), window.end.ISO8601Format())
        XCTAssertEqual(queryItem("hideNsfw", in: request), "true")
    }

    @MainActor
    func testContinueDismissalAndRestoreUsePersonalEndpointWithoutChangingPosition() async throws {
        let id = UUID()
        let loader = MockHTTPDataLoader(responses: [
            .json("", statusCode: 204), .json(#"{"items":[]}"#), .json("", statusCode: 204)
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)
        let service = PersonalActivityService(loader: PrismediaConsumptionStatisticsLoader(client: client))
        try await service.loader.setDismissed(true, id: id)
        _ = try await service.load(ActivitySelection(section: .resume, dismissed: true))
        try await service.loader.setDismissed(false, id: id)

        for (index, value) in [(0, true), (2, false)] {
            let request = loader.requests[index]
            XCTAssertEqual(request.url?.path, "/api/consumption/continue/\(id.uuidString.lowercased())")
            XCTAssertEqual(request.httpMethod, "PUT")
            XCTAssertEqual(queryItem("hideNsfw", in: request), "true")
            let body = try JSONDecoder().decode([String: Bool].self, from: XCTUnwrap(request.httpBody))
            XCTAssertEqual(body, ["dismissed": value])
        }
        let shelf = loader.requests[1]
        XCTAssertEqual(shelf.url?.path, "/api/entities/shelf")
        XCTAssertEqual(queryItem("dismissed", in: shelf), "true")
        XCTAssertEqual(queryItem("status", in: shelf), "in-progress")
        XCTAssertEqual(queryItem("sort", in: shelf), "last-active")
    }

    func testFetchConsumptionStatisticsUsesTypedFiltersAndDecodesHistory() async throws {
        let loader = MockHTTPDataLoader(responses: [
            .json(
                """
                {
                  "from": "2026-01-01T00:00:00Z",
                  "to": "2026-07-01T00:00:00Z",
                  "totalEvents": 5,
                  "accessedCount": 2,
                  "completedCount": 2,
                  "skippedCount": 1,
                  "distinctEntityCount": 1,
                  "activeSeconds": 7200,
                  "viewingSeconds": 0,
                  "readingSeconds": 5400,
                  "listeningSeconds": 1800,
                  "topEntities": [{
                    "id": "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa",
                    "kind": "audio-track",
                    "title": "Signals",
                    "coverUrl": null,
                    "accessedCount": 2,
                    "completedCount": 2,
                    "skippedCount": 1,
                    "activeSeconds": 7200,
                    "firstEventAt": "2026-06-01T12:00:00Z",
                    "lastEventAt": "2026-06-30T12:00:00Z"
                  }],
                  "recentEvents": [{
                    "id": "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb",
                    "entityId": "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa",
                    "entityKind": "audio-track",
                    "entityTitle": "Signals",
                    "coverUrl": null,
                    "kind": "completed",
                    "occurredAt": "2026-06-30T12:00:00Z",
                    "positionSeconds": 180.5,
                    "durationSeconds": 181
                  }],
                  "dailyEvents": [{
                    "date":"2026-06-30",
                    "accessedCount":2,
                    "completedCount":2,
                    "skippedCount":1,
                    "activeSeconds":7200,
                    "viewingSeconds":0,
                    "listeningSeconds":1800,
                    "readingSeconds":5400
                  }],
                  "kindBreakdown": [{
                    "kind":"audio-track",
                    "totalEvents":5,
                    "accessedCount":2,
                    "completedCount":2,
                    "skippedCount":1,
                    "distinctEntityCount":1,
                    "activeSeconds":7200
                  }],
                  "rhythm": [{
                    "dayOfWeek":2,
                    "hour":20,
                    "accessedCount":2,
                    "completedCount":2,
                    "skippedCount":1
                  }]
                }
                """)
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)
        let from = Date(timeIntervalSince1970: 1_767_225_600)
        let to = Date(timeIntervalSince1970: 1_782_864_000)

        let response = try await client.fetchConsumptionStatistics(
            ConsumptionStatisticsQuery(
                from: from,
                to: to,
                kind: .audioTrack,
                eventKind: .completed,
                utcOffsetMinutes: -300
            )
        )

        XCTAssertEqual(response.totalEvents, 5)
        XCTAssertEqual(response.accessedCount, 2)
        XCTAssertEqual(response.activeSeconds, 7_200)
        XCTAssertEqual(response.readingSeconds, 5_400)
        XCTAssertEqual(response.listeningSeconds, 1_800)
        XCTAssertEqual(response.dailyEvents.first?.totalCount, 5)
        XCTAssertEqual(response.kindBreakdown.first?.activeSeconds, 7_200)
        XCTAssertEqual(response.rhythm.first?.totalEvents, 5)
        XCTAssertEqual(response.recentEvents.first?.positionSeconds, 180.5)
        let request = try XCTUnwrap(loader.requests.first)
        XCTAssertEqual(request.url?.path, "/api/consumption/statistics")
        XCTAssertEqual(queryItem("kind", in: request), "audio-track")
        XCTAssertEqual(queryItem("eventKind", in: request), "completed")
        XCTAssertEqual(queryItem("hideNsfw", in: request), "true")
        XCTAssertEqual(queryItem("utcOffsetMinutes", in: request), "-300")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer token")
    }

    private func queryItem(_ name: String, in request: URLRequest) -> String? {
        guard let url = request.url else { return nil }
        return URLComponents(url: url, resolvingAgainstBaseURL: false)?
            .queryItems?
            .first { $0.name == name }?
            .value
    }

    private func entityDetailJSON(id: UUID, kind: String = "movie", rating: Int?) -> String {
        let ratingCapability = rating.map { #", { "kind": "rating", "value": \#($0) }"# } ?? ""
        return """
            {
              "id": "\(id.uuidString)",
              "kind": "\(kind)",
              "title": "Updated Movie",
              "hasSourceMedia": true,
              "capabilities": [
                { "kind": "flags", "isFavorite": true, "isNsfw": false, "isOrganized": false, "isWanted": false }
                \(ratingCapability)
              ],
              "childrenByKind": [],
              "relationships": []
            }
            """
    }

    private func creditDetailJSON(id: UUID, kind: String, personID: UUID, character: String) -> String {
        """
        {
          "id": "\(id.uuidString)",
          "kind": "\(kind)",
          "title": "Credit Detail",
          "capabilities": [
            { "kind": "credits", "items": [
              {
                "personId": "\(personID.uuidString)",
                "role": "actor",
                "character": "\(character)",
                "roles": ["actor"],
                "characters": ["\(character)"]
              }
            ] }
          ],
          "childrenByKind": [],
          "relationships": [
            {
              "kind": "person",
              "label": "Cast",
              "code": "cast",
              "entities": [
                { "id": "\(personID.uuidString)", "kind": "person", "title": "Actor" }
              ]
            }
          ]
        }
        """
    }
}

final class MockHTTPDataLoader: HTTPDataLoading, @unchecked Sendable {
    struct Response {
        let statusCode: Int
        let body: Data
        let headers: [String: String]

        static func json(_ value: String, statusCode: Int = 200) -> Response {
            Response(
                statusCode: statusCode,
                body: Data(value.utf8),
                headers: ["Content-Type": "application/json"]
            )
        }

        static func htmlRedirect(_ location: String) -> Response {
            Response(
                statusCode: 302,
                body: Data("<a>Found</a>".utf8),
                headers: [
                    "Content-Type": "text/html",
                    "Location": location,
                ]
            )
        }

        static func data(_ value: Data) -> Response {
            Response(statusCode: 200, body: value, headers: ["Content-Type": "application/octet-stream"])
        }
    }

    private var responses: [Response]
    private(set) var requests: [URLRequest] = []

    init(responses: [Response]) {
        self.responses = responses
    }

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        requests.append(request)
        let response =
            responses.isEmpty
            ? Response.json("{}", statusCode: 500)
            : responses.removeFirst()
        let url = try XCTUnwrap(request.url)
        let httpResponse = try XCTUnwrap(
            HTTPURLResponse(
                url: url,
                statusCode: response.statusCode,
                httpVersion: nil,
                headerFields: response.headers
            ))
        return (response.body, httpResponse)
    }
}

extension PrismediaAPIClientTests {
    func testAttentionKeepsReviewReadOnlyAndRetriesOnlyTheSpecifiedRoot() async throws {
        let root = "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee"
        let loader = MockHTTPDataLoader(responses: [
            .json("""
                [{"libraryRootId":"\(root)","label":"Films","affectedFiles":"37","partial":true,"empty":false},
                 {"libraryRootId":"\(UUID())","label":"Music","affectedFiles":5,"empty":false},
                 {"libraryRootId":"\(UUID())","label":"Books","affectedFiles":0,"empty":true,"partial":true}]
                """),
            .json("""
                {"matches":{"count":"7","previewIds":["\(root)"]},"identifyErrors":{"count":0,"previewIds":[]},
                 "manualImports":{"count":2,"previewIds":[]},"failedDownloads":{"count":0,"previewIds":[]}}
                """),
            .json(#"{"items":[],"totalCount":"23"}"#),
            .json(#"{"scansQueued":"0"}"#),
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "test", loader: loader)
        let issues = try await client.attentionStorage()
        XCTAssertEqual(issues.map(\.canRetry), [true, false, false])
        let issue = try XCTUnwrap(issues.first)
        XCTAssertEqual(issue.affectedFiles, 37)
        let work = try await client.attentionWork()
        XCTAssertEqual(work.matches.count, 7)
        XCTAssertEqual(work.matches.previewIds, [issue.id])
        let count = try await client.attentionUnorganizedCount()
        XCTAssertEqual(count, 23)
        XCTAssertEqual(loader.requests.map(\.httpMethod), ["GET", "GET", "GET"])
        let search = try XCTUnwrap(loader.requests.last?.url?.query)
        XCTAssertTrue(search.contains("hasFile=true"))
        XCTAssertTrue(search.contains("organized=false"))
        let jobs = try await client.retryStorageScan(rootID: issue.id)
        XCTAssertEqual(jobs, 0)
        XCTAssertEqual(loader.requests.last?.httpMethod, "POST")
        XCTAssertEqual(loader.requests.last?.url?.path, "/api/attention/storage/\(root)/retry")
        XCTAssertTrue(loader.requests.allSatisfy { $0.url?.query?.contains("hideNsfw=true") == true })
    }
}
