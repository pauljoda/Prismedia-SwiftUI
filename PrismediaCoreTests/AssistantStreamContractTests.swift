import XCTest

@testable import PrismediaCore

/// Guards the assistant's wire contract with the server: the AI SDK UI message stream it sends while a
/// reply streams, and the stored parts it returns for history, must build the same message.
@MainActor
final class AssistantStreamContractTests: XCTestCase {
    private let runID = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
    private let episodeID = UUID(uuidString: "22222222-2222-2222-2222-222222222222")!

    private var streamLines: [String] {
        [
            #"data: {"type":"start","messageMetadata":{"conversationId":"33333333-3333-3333-3333-333333333333","runId":"\#(runID)"}}"#,
            "",
            ": keep-alive",
            #"data: {"type":"start-step"}"#,
            #"data: {"type":"tool-input-available","toolCallId":"c1","toolName":"search_moments","input":{"terms":["fever"]}}"#,
            #"data: {"type":"tool-output-available","toolCallId":"c1","output":{"candidates":[{"entityId":"\#(episodeID)","kind":"video-episode","title":"Pikachu's Fever","seriesTitle":"Pocket Critters","seasonNumber":1,"episodeNumber":3,"owned":true,"confidence":"strong","score":4.5,"bestMomentSeconds":55,"evidence":[{"ref":"e1","kind":"subtitle-cue","entityId":"\#(episodeID)","text":"He has a fever.","startSeconds":60}]}]}}"#,
            #"data: {"type":"data-evidence","id":"e1","data":{"ref":"e1","kind":"subtitle-cue","entityId":"\#(episodeID)","text":"He has a fever.","startSeconds":60}}"#,
            #"data: {"type":"text-start","id":"t1"}"#,
            #"data: {"type":"text-delta","id":"t1","delta":"It is "}"#,
            #"data: {"type":"text-delta","id":"t1","delta":"S01E03 [e1]."}"#,
            #"data: {"type":"data-run","id":"run","data":{"runId":"\#(runID)","status":"running"}}"#,
            #"data: {"type":"data-run","id":"run","data":{"runId":"\#(runID)","status":"completed"}}"#,
            #"data: {"type":"finish","finishReason":"stop"}"#,
            "data: [DONE]",
        ]
    }

    func testAnswerBlocksKeepFormattingAndFitTablesIntoNarrowChats() {
        let blocks = AssistantMarkdownBlock.parse("""
        ### Evening music
        - **Quiet keys** [e1]
        - [Listen](https://example.org)

        | Title | Length |
        | --- | --- |
        | Quiet keys | 3:27 |
        """)
        XCTAssertEqual(blocks.first?.heading, 3)
        XCTAssertEqual(blocks.compactMap(\.marker), ["•", "•"])
        XCTAssertEqual(blocks.compactMap(\.column), ["Title", "Length"])
        XCTAssertTrue(blocks.contains { String($0.content.characters) == "Quiet keys [e1]" })
        XCTAssertTrue(blocks.contains { $0.content.runs.contains { $0.inlinePresentationIntent?.contains(.stronglyEmphasized) == true } })
        XCTAssertFalse(blocks.contains { $0.content.runs.contains { $0.link != nil } })
    }

    func testOnlyCatalogResultsCanBecomeInteractiveTitles() throws {
        let output: JSONValue = .array([.object([
            "id": .string(episodeID.uuidString), "title": .string("First Light"),
            "kind": .string(PrismediaContractCodes.EntityKind.video),
        ])])
        var step = AssistantToolStep(id: "titles", tool: PrismediaContractCodes.AssistantToolKind.readApp,
                                     state: .done, output: output)
        XCTAssertTrue(AssistantTitleReference.catalog(in: step).isEmpty)
        step = AssistantToolStep(id: step.id, tool: PrismediaContractCodes.AssistantToolKind.findTitles,
                                 state: .done, output: output)
        let item = try XCTUnwrap(AssistantTitleReference.catalog(in: step).first)
        let text = "[wrong](entity:\(episodeID)) [unknown](entity:\(runID)) [by kind](comic-series:\(episodeID)) "
            + "[unknown kind](movie:\(runID)) [outside](https://example.org/\(episodeID))"
        let block = try XCTUnwrap(AssistantMarkdownBlock.parse(text, titles: [item.id: item]).first)
        XCTAssertEqual(String(block.content.characters), "First Light unknown First Light unknown kind outside")
        XCTAssertEqual(block.content.runs.compactMap(\.link).compactMap(AssistantTitleReference.id(for:)), [episodeID, episodeID])
        XCTAssertEqual(block.content.runs.compactMap(\.link).count, 2)
    }

    func testLibraryToolResultsNameTitlesAndDecodeTotalsAndCorrections() throws {
        let json = #"""
        [{"type":"tool-browse_library","toolCallId":"b","state":"output-available",
          "output":[{"id":"\#(episodeID)","kind":"movie","title":"First Light","owned":true,"childCount":0,"details":{"year":2002}}]},
         {"type":"tool-read_stats","toolCallId":"s","state":"output-available","output":{"from":"2026-11-24","to":"2026-12-23",
          "current":{"viewingSeconds":7200.5,"listeningSeconds":0,"readingSeconds":0,"finished":2,"activeDays":1,"totalSeconds":7200.5,
            "top":[{"id":"\#(runID)","kind":"video-series","title":"Night Watch","seconds":7200,"finished":2}]}}},
         {"type":"data-proposal","data":{"id":"\#(runID)","status":"pending","summary":"Correct","targets":[
            {"entityId":"44444444-4444-4444-4444-444444444444","kind":"book","title":"Harbor","detail":null}],
          "values":{"details":{"title":"New","description":null,"releaseDate":null,"addTags":["Cozy"],"removeTags":["Drama"],
            "changes":[{"field":"title","before":null,"after":"New"}]}}}}]
        """#
        let stored = try JSONDecoder().decode([JSONValue].self, from: Data(json.utf8))
        let parts = stored.enumerated().compactMap { AssistantHistoryDecoder.part($1, index: $0) }
        let message = AssistantMessage(id: "reply", role: .assistant, parts: parts)
        XCTAssertEqual(Set(message.namedTitles.values.map(\.title)), ["First Light", "Night Watch", "Harbor"])
        guard case .tool(let statistics) = parts[1], case .proposal(let proposal) = parts[2] else { return XCTFail("Unexpected parts.") }
        let stats = try XCTUnwrap(AssistantToolOutputs.stats(in: statistics))
        XCTAssertEqual(stats.current.viewingSeconds, 7200.5)
        XCTAssertNil(stats.before)
        let correction = try XCTUnwrap(proposal.correction)
        XCTAssertEqual(correction.changes, [AssistantDetailChange(field: PrismediaContractCodes.MetadataPatchField.title, before: nil, after: "New")])
        XCTAssertEqual(correction.addTags + correction.removeTags, ["Cozy", "Drama"])
    }

    func testStreamedChunksBuildTheReply() throws {
        var reply = AssistantMessage(id: "r", role: .assistant)
        for line in streamLines {
            guard let payload = AssistantEventStreamParser.payload(of: line),
                let chunk = AssistantEventStreamParser.chunk(from: payload)
            else { continue }
            XCTAssertNil(reply.apply(chunk))
        }

        XCTAssertEqual(reply.runID, runID)
        XCTAssertEqual(reply.texts, ["It is S01E03 [e1]."])
        XCTAssertEqual(reply.runInfo?.status, PrismediaContractCodes.AssistantRunStatus.completed)
        XCTAssertEqual(reply.parts.filter { if case .run = $0 { true } else { false } }.count, 1)
        guard case .tool(let step)? = reply.parts.first else { return XCTFail("Expected the tool step first.") }
        let candidate = try XCTUnwrap(AssistantToolOutputs.moments(in: step).first)
        XCTAssertEqual(candidate.entityId, episodeID)
        XCTAssertEqual(candidate.bestMomentSeconds, 55)
        XCTAssertEqual(AssistantCitationText.citedReferences(in: reply.texts, known: Set(reply.evidenceByReference.keys)), ["e1"])
    }

    func testStreamAndHistoryKeepOneProposalPerDecision() throws {
        var reply = AssistantMessage(id: "reply", role: .assistant)
        for status in [PrismediaContractCodes.AssistantProposalStatus.pending, PrismediaContractCodes.AssistantProposalStatus.applied] {
            let json = #"{"type":"data-proposal","data":{"id":"\#(runID)","status":"\#(status)","summary":"Change","targets":[],"values":{"favorite":true}}}"#
            let chunk = try XCTUnwrap(AssistantEventStreamParser.chunk(from: json))
            XCTAssertNil(reply.apply(chunk))
            let stored = try JSONDecoder().decode(JSONValue.self, from: Data(json.utf8))
            XCTAssertEqual(reply.parts, [try XCTUnwrap(AssistantHistoryDecoder.part(stored, index: 0))])
        }
    }

    func testPausedHistoryOverridesStaleStreamAndKeepsTheConnection() throws {
        let json = #"""
        {"id":"33333333-3333-3333-3333-333333333333","title":"Review","model":{"providerId":"\#(episodeID)","model":"fixture"},
         "messages":[{"id":"a","role":"assistant","runId":"\#(runID)","runStatus":"paused","parts":[
          {"type":"data-run","data":{"runId":"\#(runID)","status":"running","provider":"Local","inputTokens":45,"usesChatGptPlan":true,
              "previous":{"knownUsd":0.02,"inputTokens":72,"outputTokens":6,"incomplete":false}}}]}]}
        """#
        let detail = try PrismediaJSON.decoder().decode(AssistantConversationDetail.self, from: Data(json.utf8))
        let last = try XCTUnwrap(AssistantHistoryDecoder.messages(from: detail).last?.runInfo)
        XCTAssertEqual(last.status, PrismediaContractCodes.AssistantRunStatus.paused)
        XCTAssertFalse(last.isActive)
        XCTAssertEqual(last.provider, "Local")
        XCTAssertEqual(detail.model?.providerId, episodeID)
        var spend = AssistantChatSpend()
        spend.include(last)
        XCTAssertEqual(spend.knownUsd, 0.02)
        XCTAssertEqual(spend.inputTokens, 117)
        XCTAssertEqual(spend.usesChatGptPlan, true)
        XCTAssertFalse(spend.incomplete)
    }

    func testStoredPartsRebuildTheSameReply() throws {
        let json = #"""
        {"id":"33333333-3333-3333-3333-333333333333","title":"Fever","messages":[
          {"id":"u","role":"user","parts":[{"type":"text","text":"Pikachu is sick"}]},
          {"id":"a","role":"assistant","runId":"\#(runID)","runStatus":"completed","parts":[
            {"type":"step-start"},
            {"type":"tool-search_provider_episodes","toolCallId":"c2","state":"output-available","input":{"terms":["cold"]},
             "output":{"candidates":[{"seriesId":"\#(episodeID)","seriesTitle":"Pocket Critters","seasonNumber":2,"episodeNumber":7,
               "title":"A Cold Snap","overview":null,"airDate":null,"localEntityId":null,"score":2,"evidence":[],
               "request":{"kind":"season","pluginId":"tmdb","namespace":"tmdbseason","value":"2"}}]}},
            {"type":"text","text":"Not in your library.","state":"done"},
            {"type":"data-run","id":"run","data":{"runId":"\#(runID)","status":"completed"}}
          ]}
        ]}
        """#
        let detail = try PrismediaJSON.decoder().decode(AssistantConversationDetail.self, from: Data(json.utf8))
        let messages = AssistantHistoryDecoder.messages(from: detail)

        XCTAssertEqual(messages.map(\.role), [.user, .assistant])
        XCTAssertEqual(messages[1].texts, ["Not in your library."])
        guard case .tool(let step)? = messages[1].parts.first else { return XCTFail("Expected the tool step.") }
        let missing = try XCTUnwrap(AssistantToolOutputs.missingEpisodes(in: step).first)
        XCTAssertEqual(missing.request.kind, PrismediaContractCodes.RequestMediaKind.season)
        XCTAssertNil(missing.localEntityId)
    }

    func testContextKeepsOnlyThePlayingItemsPositionAndRespectsSelectionLimit() throws {
        let session = AssistantSession()
        session.present(context: AssistantContext(entityID: episodeID, title: "Playing", positionSeconds: 42))
        session.addContext(EntityThumbnail(id: episodeID, kind: .videoEpisode, title: "Duplicate"))
        for index in 1...9 {
            session.addContext(EntityThumbnail(id: UUID(), kind: .movie, title: "Movie \(index)"))
        }
        XCTAssertEqual(session.pendingContext.count, 8)
        XCTAssertEqual(AssistantContextReference(session.pendingContext)?.positionSeconds, 42)
        session.removeContext(episodeID)
        XCTAssertEqual(session.pendingContext.count, 7)
        XCTAssertNil(AssistantContextReference(session.pendingContext)?.positionSeconds)
        session.startNew(using: PrismediaAssistantService(client: PrismediaAPIClient(serverURL: URL(string: "https://media.example.test")!)))
        XCTAssertTrue(session.pendingContext.isEmpty)
    }

    func testResumingAStreamUsesTheCurrentDevicePreference() throws {
        let client = PrismediaAPIClient(serverURL: URL(string: "https://media.example.test")!)
        func visibility() throws -> String? {
            let url = try XCTUnwrap(client.assistantRunStreamRequest(runID: runID).url)
            return URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "showNsfw" }?.value
        }
        XCTAssertEqual(try visibility(), "false")
        client.updateNsfwContentPreference(true)
        XCTAssertEqual(try visibility(), "true")
        client.updateNsfwContentPreference(false)
        XCTAssertEqual(try visibility(), "false")
    }

    func testAvailabilityRecoversAfterAnOlderServerIsUpdatedWithoutSigningOut() async {
        let loader = MockHTTPDataLoader(responses: [
            .json("{}", statusCode: 404),
            .json(#"{"modelConfigured":false,"indexedSubtitleTracks":0}"#),
            .json(#"{"modelConfigured":true,"model":"local","indexedSubtitleTracks":12}"#),
            .json("{}", statusCode: 503),
            .json("{}", statusCode: 404),
        ])
        let client = PrismediaAPIClient(serverURL: URL(string: "https://media.example.test")!, accessToken: "token", loader: loader)
        let service = PrismediaAssistantService(client: client)
        let session = AssistantSession()

        await session.checkAvailability(using: service)
        XCTAssertEqual(session.isAvailable, false)
        await session.checkAvailability(using: service)
        XCTAssertEqual(session.isAvailable, true)
        XCTAssertEqual(session.serverStatus?.modelConfigured, false)
        await session.checkAvailability(using: service)
        XCTAssertEqual(session.serverStatus?.modelConfigured, true)
        session.present(context: nil)
        session.draft = "Find this scene"
        await session.checkAvailability(using: service)
        XCTAssertTrue(session.isPresented)
        XCTAssertEqual(session.draft, "Find this scene")
        XCTAssertEqual(session.serverStatus?.model, "local")
        await session.checkAvailability(using: service)
        XCTAssertEqual(session.isAvailable, false)
        XCTAssertNil(session.serverStatus)
        XCTAssertFalse(session.isPresented)
    }

    func testTemporaryUploadUsesBoundedChunksAndExactOffsets() async throws {
        let chunk = 8 * 1024 * 1024
        let size = chunk + 17
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        try Data(repeating: 1, count: size).write(to: file)
        let loader = MockHTTPDataLoader(responses: [0, chunk, size].map {
            .json(#"{"id":"\#(runID)","bytes":"\#(size)","received":\#($0)}"#)
        })
        let client = PrismediaAPIClient(serverURL: URL(string: "https://media.example.test")!, accessToken: "token", loader: loader)
        let staged = try await client.stageAssistantFile(file) { _ in }
        XCTAssertEqual(staged.received, Int64(size))
        let requests = loader.requests.dropFirst()
        XCTAssertEqual(requests.map { $0.httpBody?.count }, [chunk, 17])
        XCTAssertEqual(requests.map { $0.url?.query }, ["offset=0", "offset=\(chunk)"])
        XCTAssertTrue(requests.allSatisfy { $0.httpMethod == "PUT" && $0.value(forHTTPHeaderField: "Authorization") == "Bearer token" })
    }

    func testChatPostsTheMessageAndSurfacesProblems() async throws {
        let streamer = LineStreamer(status: 400, lines: [#"{"code":"request_invalid","message":"Add a model first."}"#])
        let client = PrismediaAPIClient(serverURL: URL(string: "https://media.example.test")!, accessToken: "token")
        let service = PrismediaAssistantService(client: client, streamer: streamer)

        do {
            _ = try await service.send(
                conversationID: nil, text: "hello",
                context: [AssistantContext(entityID: episodeID, title: nil, positionSeconds: 12),
                          AssistantContext(entityID: runID, title: "Private display name")], showsNsfw: true,
                model: AssistantModelChoice(providerId: runID, model: "fixture"), extended: true,
                attachments: [AssistantAttachment(id: runID, shareContent: false)]
            )
            XCTFail("Expected the problem to surface.")
        } catch PrismediaAPIError.httpStatus(400, let problem) {
            XCTAssertEqual(problem?.message, "Add a model first.")
        }

        let request = try XCTUnwrap(streamer.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/assistant/chat")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Accept"), "text/event-stream")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer token")
        let body = try XCTUnwrap(request.httpBody.flatMap { try JSONSerialization.jsonObject(with: $0) as? [String: Any] })
        XCTAssertEqual(body["extended"] as? Bool, true)
        XCTAssertEqual((body["model"] as? [String: Any])?["model"] as? String, "fixture")
        let attachment = try XCTUnwrap((body["attachments"] as? [[String: Any]])?.first)
        XCTAssertEqual(attachment["shareContent"] as? Bool, false)
        XCTAssertEqual(attachment["id"] as? String, runID.uuidString)
        XCTAssertEqual(body["text"] as? String, "hello")
        XCTAssertEqual(body["showNsfw"] as? Bool, false)
        let context = try XCTUnwrap(body["context"] as? [String: Any])
        XCTAssertEqual(context["additionalEntityIds"] as? [String], [runID.uuidString])
        XCTAssertNil(context["title"])
        XCTAssertEqual((body["context"] as? [String: Any])?["positionSeconds"] as? Double, 12)
    }
}

private final class LineStreamer: HTTPLineStreaming, @unchecked Sendable {
    private let status: Int
    private let lines: [String]
    private(set) var requests: [URLRequest] = []

    init(status: Int, lines: [String]) {
        self.status = status
        self.lines = lines
    }

    func lines(for request: URLRequest) async throws -> (AsyncThrowingStream<String, Error>, URLResponse) {
        requests.append(request)
        let lines = lines
        let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!
        return (AsyncThrowingStream { continuation in
            for line in lines { continuation.yield(line) }
            continuation.finish()
        }, response)
    }
}
