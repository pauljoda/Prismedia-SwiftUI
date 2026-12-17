import XCTest

@testable import PrismediaCore

final class RequestActivityAPIClientTests: XCTestCase {
    private let serverURL = URL(string: "https://media.example.test")!
    private let acquisitionID = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
    private let candidateID = UUID(uuidString: "22222222-2222-2222-2222-222222222222")!
    private let entityID = UUID(uuidString: "33333333-3333-3333-3333-333333333333")!
    private let monitorID = UUID(uuidString: "44444444-4444-4444-4444-444444444444")!
    private let blocklistID = UUID(uuidString: "55555555-5555-5555-5555-555555555555")!

    func testActivityListsUseExactRoutesQueriesAndSharedNsfwPolicy() async throws {
        let loader = MockHTTPDataLoader(responses: [
            .json("[]"),
            .json(#"{"items":[],"total":"0"}"#),
            .json(#"{"items":[],"total":0}"#),
            .json("[]"),
            .json("[]"),
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)

        _ = try await client.listRequestActivityDownloads()
        _ = try await client.listRequestActivityWanted(.missing, page: 2, pageSize: 25, kind: .book)
        _ = try await client.listRequestActivityWanted(.cutoffUnmet, page: 3, pageSize: 10)
        _ = try await client.listRequestActivityHistory(limit: 200, entityID: entityID)
        _ = try await client.listRequestActivityBlocklist()

        XCTAssertEqual(
            loader.requests.map(\.url?.path),
            [
                "/api/acquisitions/downloads",
                "/api/monitors/missing",
                "/api/monitors/cutoff-unmet",
                "/api/acquisitions/history",
                "/api/acquisitions/blocklist",
            ])
        XCTAssertTrue(loader.requests.allSatisfy { $0.httpMethod == "GET" })
        XCTAssertEqual(queryItem("page", in: loader.requests[1]), "2")
        XCTAssertEqual(queryItem("pageSize", in: loader.requests[1]), "25")
        XCTAssertEqual(queryItem("kind", in: loader.requests[1]), "book")
        XCTAssertEqual(queryItem("hideNsfw", in: loader.requests[1]), "true")
        XCTAssertEqual(queryItem("hideNsfw", in: loader.requests[2]), "true")
        XCTAssertEqual(queryItem("limit", in: loader.requests[3]), "200")
        XCTAssertEqual(queryItem("entityId", in: loader.requests[3]), entityID.uuidString.lowercased())
    }

    func testWantedListUsesUpdatedSharedNsfwPreference() async throws {
        let loader = MockHTTPDataLoader(responses: [
            .json(#"{"items":[],"total":0}"#),
            .json(#"{"items":[],"total":0}"#),
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)

        _ = try await client.listRequestActivityWanted(.missing)
        client.updateNsfwContentPreference(true)
        _ = try await client.listRequestActivityWanted(.missing)

        XCTAssertEqual(queryItem("hideNsfw", in: loader.requests[0]), "true")
        XCTAssertEqual(queryItem("hideNsfw", in: loader.requests[1]), "false")
    }

    func testBulkBlocklistClearUsesOptionalEntityAndTimeScope() async throws {
        let loader = MockHTTPDataLoader(responses: [
            .json(#"{"removed":"3"}"#),
            .json(#"{"removed":7}"#),
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)
        let cutoff = ISO8601DateFormatter().date(from: "2026-07-22T12:00:00Z")!

        let scoped = try await client.clearAcquisitionBlocklist(
            entityID: entityID,
            createdAfter: cutoff
        )
        let all = try await client.clearAcquisitionBlocklist()

        XCTAssertEqual(scoped.removed, 3)
        XCTAssertEqual(all.removed, 7)
        XCTAssertTrue(loader.requests.allSatisfy { $0.httpMethod == "DELETE" })
        XCTAssertTrue(loader.requests.allSatisfy { $0.url?.path == "/api/acquisitions/blocklist" })
        XCTAssertEqual(queryItem("entityId", in: loader.requests[0]), entityID.uuidString.lowercased())
        XCTAssertEqual(queryItem("createdAfter", in: loader.requests[0]), "2026-07-22T12:00:00Z")
        XCTAssertNil(loader.requests[1].url?.query)
    }

    func testActivityRowsDefensivelyDecodeEvolvingOptionalAndNumericFields() async throws {
        let loader = MockHTTPDataLoader(responses: [
            .json(
                """
                [{
                  "acquisitionId":"\(acquisitionID.uuidString)",
                  "kind":"future-kind",
                  "title":"Future Download",
                  "status":"downloading",
                  "statusMessage":null,
                  "progress":"0.42",
                  "updatedAt":"2026-07-12T12:00:00.1234567Z"
                }]
                """
            ),
            .json(
                """
                {"items":[{
                  "monitorId":"\(monitorID.uuidString)",
                  "acquisitionId":null,
                  "entityId":null,
                  "kind":"book",
                  "title":"Wanted Book",
                  "monitorStatus":"active",
                  "acquisitionStatus":null,
                  "lastSearchedAt":null,
                  "nextSearchAt":null,
                  "ownedQuality":null,
                  "cutoffQuality":null,
                  "barrenSearches":"3"
                }],"total":"1"}
                """
            ),
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)

        let downloads = try await client.listRequestActivityDownloads()
        let wanted = try await client.listRequestActivityWanted(.missing)

        XCTAssertEqual(downloads.first?.kind.rawValue, "future-kind")
        XCTAssertEqual(downloads.first?.progress, 0.42)
        XCTAssertNil(downloads.first?.clientName)
        XCTAssertNil(downloads.first?.bookRendition)
        XCTAssertEqual(wanted.total, 1)
        XCTAssertEqual(wanted.items.first?.barrenSearches, 3)
        XCTAssertNil(wanted.items.first?.posterURL)
    }

    func testAcquisitionReviewAndCandidateCommandsUseExactContracts() async throws {
        let detail = acquisitionDetailJSON
        let loader = MockHTTPDataLoader(responses: [
            .json(detail),
            .json(detail),
            .json(detail),
            .json(detail),
            .json(detail),
            .json(detail),
            .json("", statusCode: 204),
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)

        let loaded = try await client.fetchRequestActivityAcquisition(id: acquisitionID)
        _ = try await client.queueRequestActivityRelease(acquisitionID: acquisitionID, candidateID: candidateID)
        _ = try await client.blocklistRequestActivityCandidate(acquisitionID: acquisitionID, candidateID: candidateID)
        _ = try await client.researchRequestActivityAcquisition(id: acquisitionID)
        _ = try await client.retryRequestActivityImport(id: acquisitionID, allowFormatChange: true)
        _ = try await client.cancelRequestActivityAcquisition(id: acquisitionID)
        try await client.removeRequestActivityAcquisition(id: acquisitionID)

        XCTAssertEqual(loaded.summary.id, acquisitionID)
        XCTAssertEqual(loaded.candidates.first?.protocol.rawValue, "torrent")
        XCTAssertEqual(loaded.candidates.first?.rejections.first?.rawValue, "wrong-year")
        XCTAssertEqual(
            loader.requests.map(\.url?.path),
            [
                "/api/acquisitions/\(acquisitionID.uuidString.lowercased())",
                "/api/acquisitions/\(acquisitionID.uuidString.lowercased())/queue",
                "/api/acquisitions/\(acquisitionID.uuidString.lowercased())/candidates/\(candidateID.uuidString.lowercased())/blocklist",
                "/api/acquisitions/\(acquisitionID.uuidString.lowercased())/search",
                "/api/acquisitions/\(acquisitionID.uuidString.lowercased())/import",
                "/api/acquisitions/\(acquisitionID.uuidString.lowercased())/cancel",
                "/api/acquisitions/\(acquisitionID.uuidString.lowercased())",
            ])
        XCTAssertEqual(loader.requests.map(\.httpMethod), ["GET", "POST", "POST", "POST", "POST", "POST", "DELETE"])

        let queueBody = try body(in: loader.requests[1])
        XCTAssertEqual(queueBody["candidateId"] as? String, candidateID.uuidString)
        let searchBody = try body(in: loader.requests[3])
        XCTAssertTrue(searchBody.keys.contains("query"))
        XCTAssertTrue(searchBody["query"] is NSNull)
        let retryBody = try body(in: loader.requests[4])
        XCTAssertEqual(retryBody["allowFormatChange"] as? Bool, true)
        XCTAssertNil(loader.requests[2].httpBody)
        XCTAssertNil(loader.requests[5].httpBody)
    }

    func testTransferFilesHistoryAndBlocklistDecodeExactContracts() async throws {
        let loader = MockHTTPDataLoader(responses: [
            .json("", statusCode: 204),
            .json(
                #"{"progress":"0.5","state":"downloading","totalSizeBytes":"1024","downloadSpeedBytesPerSecond":"256.5","etaSeconds":"4","seeds":"7","peers":2,"savePath":"/downloads/item","pieceStates":[0,"1",2]}"#
            ),
            .json(#"{"imported":false,"files":[{"name":"item.mkv","sizeBytes":"1024","progress":"0.5"}]}"#),
            .json("[\(historyJSON)]"),
            .json("[\(blocklistJSON)]"),
            .json("", statusCode: 204),
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)

        let absentTransfer = try await client.fetchRequestActivityTransfer(id: acquisitionID)
        let transfer = try await client.fetchRequestActivityTransfer(id: acquisitionID)
        let files = try await client.fetchRequestActivityFiles(id: acquisitionID)
        let history = try await client.listRequestActivityHistory()
        let blocklist = try await client.listRequestActivityBlocklist()
        try await client.removeRequestActivityBlocklistEntry(id: blocklistID)

        XCTAssertNil(absentTransfer)
        XCTAssertEqual(transfer?.totalSizeBytes, 1_024)
        XCTAssertEqual(transfer?.pieceStates, [0, 1, 2])
        XCTAssertEqual(files.files.first?.name, "item.mkv")
        XCTAssertEqual(files.files.first?.sizeBytes, 1_024)
        XCTAssertEqual(history.first?.event.rawValue, "grabbed")
        XCTAssertEqual(blocklist.first?.reason.rawValue, "failed")
        XCTAssertEqual(blocklist.first?.entityID, entityID)
        XCTAssertEqual(blocklist.first?.entityKind, .book)
        XCTAssertEqual(blocklist.first?.entityTitle, "Example")
        XCTAssertEqual(
            loader.requests[5].url?.path, "/api/acquisitions/blocklist/\(blocklistID.uuidString.lowercased())")
        XCTAssertEqual(loader.requests[5].httpMethod, "DELETE")
    }

    func testManualTorrentUploadUsesMultipartFileContract() async throws {
        let loader = MockHTTPDataLoader(responses: [.json(acquisitionDetailJSON)])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)
        let torrent = Data([0x64, 0x34, 0x3a, 0x69, 0x6e, 0x66, 0x6f])

        _ = try await client.uploadRequestActivityTorrent(
            RequestActivityManualTorrentUpload(
                acquisitionID: acquisitionID,
                fileName: "Example.torrent",
                data: torrent
            ))

        let request = try XCTUnwrap(loader.requests.first)
        XCTAssertEqual(
            request.url?.path,
            "/api/acquisitions/\(acquisitionID.uuidString.lowercased())/upload-torrent"
        )
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer token")
        let contentType = try XCTUnwrap(request.value(forHTTPHeaderField: "Content-Type"))
        XCTAssertTrue(contentType.hasPrefix("multipart/form-data; boundary=PrismediaBoundary-"))
        let body = try XCTUnwrap(request.httpBody)
        let text = String(decoding: body, as: UTF8.self)
        XCTAssertTrue(text.contains("name=\"file\"; filename=\"Example.torrent\""))
        XCTAssertTrue(text.contains("Content-Type: application/x-bittorrent"))
        XCTAssertTrue(body.range(of: torrent) != nil)
    }

    /// Uses the real URLSession transport: only CFNetwork can show that it accepts the body stream.
    @MainActor
    func testManualContentUploadStreamsCanonicalMultipartContractAndProgress() async throws {
        let server = try await LoopbackUploadServer.start(responseJSON: acquisitionDetailJSON)
        defer { server.stop() }
        let payload = Data((0..<600_000).map { UInt8(truncatingIfNeeded: $0 &* 31 ^ $0 >> 8) })
        let fileURL = try temporaryUploadFile(payload)
        defer { try? FileManager.default.removeItem(at: fileURL) }
        var progress: [Double] = []

        let detail = try await PrismediaAPIClient(serverURL: server.url, accessToken: "token")
            .uploadRequestActivityContent(
                manualUpload(fileURL, sizeBytes: payload.count),
                progress: { progress.append($0) }
            )

        XCTAssertEqual(detail.summary.id, acquisitionID)
        let head = try XCTUnwrap(server.requestHead)
        XCTAssertTrue(
            head.hasPrefix("POST /api/acquisitions/for-entity/\(entityID.uuidString.lowercased())/upload HTTP/1.1")
        )
        XCTAssertTrue(head.contains("Authorization: Bearer token"))
        let boundary = try XCTUnwrap(
            head.components(separatedBy: "multipart/form-data; boundary=").last?
                .components(separatedBy: "\r\n").first
        )
        let expectedBody =
            Data(
                """
                --\(boundary)\r
                Content-Disposition: form-data; name="files"; filename="Dune.pdf"\r
                Content-Type: application/pdf\r
                \r

                """.utf8
            ) + payload
            + Data(
                """
                \r
                --\(boundary)\r
                Content-Disposition: form-data; name="relativePaths"\r
                \r
                Dune/Dune.pdf\r
                --\(boundary)--\r

                """.utf8
            )
        XCTAssertTrue(server.requestBody == expectedBody)
        for _ in 0..<100 where progress.last != 1 {
            await Task.yield()
        }
        XCTAssertEqual(progress.last, 1)
        XCTAssertEqual(progress, progress.sorted())
    }

    func testManualContentUploadFailsWhenTheFileChangedAfterSelection() async throws {
        let server = try await LoopbackUploadServer.start(responseJSON: acquisitionDetailJSON)
        defer { server.stop() }
        let payload = Data(repeating: 7, count: 100_000)
        let fileURL = try temporaryUploadFile(payload)
        defer { try? FileManager.default.removeItem(at: fileURL) }
        let client = PrismediaAPIClient(serverURL: server.url, accessToken: "token")

        for declaredSize in [payload.count - 1, payload.count + 1] {
            do {
                _ = try await client.uploadRequestActivityContent(
                    manualUpload(fileURL, sizeBytes: declaredSize),
                    progress: { _ in }
                )
                XCTFail("A file that no longer matches its declared size must not be uploaded.")
            } catch let error as HTTPMultipartUploadError {
                XCTAssertEqual(error, .sourceChanged(fileURL.lastPathComponent))
            }
        }
    }

    private func temporaryUploadFile(_ payload: Data) throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("prismedia-manual-upload-\(UUID().uuidString).pdf")
        try payload.write(to: url)
        return url
    }

    private func manualUpload(_ url: URL, sizeBytes: Int) -> RequestActivityManualContentUpload {
        RequestActivityManualContentUpload(
            entityID: entityID,
            files: [
                RequestActivityManualUploadFile(
                    url: url,
                    fileName: "Dune.pdf",
                    relativePath: "Dune/Dune.pdf",
                    sizeBytes: Int64(sizeBytes),
                    contentType: "application/pdf"
                )
            ]
        )
    }

    func testRequestActivityPortIncludesExistingMonitorCommands() async throws {
        let loader = MockHTTPDataLoader(responses: [
            .json("", statusCode: 204),
            .json("", statusCode: 204),
            .json(#"{"entityPruned":false}"#),
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)
        let port: any RequestActivityServicing = client

        try await port.pauseMonitor(id: monitorID)
        try await port.resumeMonitor(id: monitorID)
        let outcome = try await port.unmonitor(id: monitorID)

        XCTAssertFalse(outcome.entityPruned)
    }

    func testManualImportValidatesMappingsAndSubmitsOnlySafePaths() async throws {
        let reviewJSON = """
            {"available":true,"targets":[
                {"entityId":"\(entityID)","title":"Part 1","position":"1"},
                {"entityId":"\(candidateID)","title":"Part 2","position":2}
            ],"files":[
                {"sourceRelativePath":"Show/Double.mkv","sizeBytes":"3123","canMap":true,"suggestedTargetEntityId":"\(entityID)"},
                {"sourceRelativePath":"First.mkv","sizeBytes":2048,"canMap":true,"suggestedTargetEntityId":"\(candidateID)"},
                {"sourceRelativePath":"Second.mkv","sizeBytes":2048,"canMap":true,"suggestedTargetEntityId":"\(candidateID)"},
                {"sourceRelativePath":"Setup.exe","sizeBytes":1024,"canMap":true,"isDangerous":true,"suggestedTargetEntityId":"\(entityID)"}
            ]}
            """
        let loader = MockHTTPDataLoader(responses: [
            .json(reviewJSON), .json(acquisitionDetailJSON), .json("", statusCode: 204),
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)
        let review = try await client.manualImportReview(id: acquisitionID)
        let path = "Show/Double.mkv"
        XCTAssertNotNil(review.confirmationWarning)
        XCTAssertEqual(review.reconciled([:]), [entityID: path, candidateID: ""])
        XCTAssertEqual(review.reconciled([entityID: "", candidateID: "Missing.mkv"]), [entityID: "", candidateID: ""])
        let blocked = ManualImportPlan(review: review, choices: [entityID: "Setup.exe"], kind: .movie)
        XCTAssertFalse(blocked.ready)
        XCTAssertTrue(blocked.selections.isEmpty)
        let shared = [entityID: path, candidateID: path]
        let album = ManualImportPlan(review: review, choices: shared, kind: .audioLibrary)
        XCTAssertFalse(album.ready)
        XCTAssertEqual(album.conflicts, [path])
        let episodes = ManualImportPlan(review: review, choices: shared, kind: .videoSeason)
        XCTAssertTrue(episodes.ready)
        XCTAssertEqual(episodes.used, [path])
        _ = try await client.submitManualImport(id: acquisitionID, selections: episodes.selections)
        try await client.rejectManualImport(id: acquisitionID)
        let endpoint = "/api/acquisitions/\(acquisitionID.uuidString.lowercased())/manual-import"
        XCTAssertEqual(loader.requests.map(\.url?.path), [endpoint, endpoint, endpoint + "/reject"])
        XCTAssertEqual(loader.requests.map(\.httpMethod), ["GET", "POST", "POST"])
        let body = try XCTUnwrap(loader.requests[1].httpBody)
        let payload = try JSONDecoder().decode([String: [[String: String]]].self, from: body)
        XCTAssertEqual(payload["selections"], [entityID, candidateID].map {
            ["targetEntityId": $0.uuidString, "sourceRelativePath": path]
        })
        XCTAssertNil(loader.requests[2].httpBody)
    }

    private var acquisitionDetailJSON: String {
        """
        {
          "summary":{
            "id":"\(acquisitionID.uuidString)",
            "status":"awaiting-selection",
            "statusMessage":null,
            "title":"Example",
            "author":null,
            "series":null,
            "year":"2026",
            "posterUrl":null,
            "progress":null,
            "createdAt":"2026-07-12T10:00:00Z",
            "updatedAt":"2026-07-12T11:00:00Z"
          },
          "candidates":[{
            "id":"\(candidateID.uuidString)",
            "indexerName":"Prowlarr",
            "title":"Example.2026",
            "sizeBytes":"2048",
            "seeders":"8",
            "peers":2,
            "protocol":"torrent",
            "accepted":false,
            "score":"12.5",
            "rejections":["wrong-year"],
            "infoUrl":null,
            "publishedAt":null
          }]
        }
        """
    }

    private var historyJSON: String {
        #"{"id":"66666666-6666-6666-6666-666666666666","acquisitionId":null,"entityId":null,"kind":"movie","event":"grabbed","title":"Example","releaseTitle":null,"indexerName":null,"downloadClientName":null,"qualityCode":null,"formatScore":null,"message":null,"createdAt":"2026-07-12T12:00:00Z"}"#
    }

    private var blocklistJSON: String {
        """
        {"id":"\(blocklistID.uuidString)","reason":"failed","title":null,"indexerName":null,"infoHash":null,"acquisitionId":null,"entityId":"\(entityID.uuidString)","entityKind":"book","entityTitle":"Example","message":null,"createdAt":"2026-07-12T12:00:00Z"}
        """
    }

    private func queryItem(_ name: String, in request: URLRequest) -> String? {
        URLComponents(url: request.url!, resolvingAgainstBaseURL: false)?
            .queryItems?
            .first(where: { $0.name == name })?
            .value
    }

    private func body(in request: URLRequest) throws -> [String: Any] {
        try XCTUnwrap(
            JSONSerialization.jsonObject(with: XCTUnwrap(request.httpBody)) as? [String: Any]
        )
    }
}
