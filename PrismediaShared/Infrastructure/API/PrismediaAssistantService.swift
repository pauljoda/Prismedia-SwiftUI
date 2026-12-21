import Foundation

/// Assistant access over the Prismedia API, streaming replies as server-sent events.
@MainActor
struct PrismediaAssistantService: AssistantServicing {
    let client: PrismediaAPIClient
    var streamer: HTTPLineStreaming = URLSession.shared

    func thumbnails(ids: [UUID]) async throws -> [EntityThumbnail] {
        let items = try await client.fetchEntityThumbnails(ids: ids)
        return items.filter { client.allowsNsfwContent || !$0.isNsfw }
    }

    func searchContext(_ term: String, cursor: String?) async throws -> EntityListResponse {
        let kinds = generatedEntityKindDefinitions.values.map(\.kind).sorted { $0.rawValue < $1.rawValue }
        let query = EntityListQuery(kinds: kinds, sort: PrismediaContractCodes.EntityListSort.relevance, cursor: cursor)
        return try await client.listEntities(query, limit: 30, search: term)
    }

    func upload(_ url: URL, progress: @escaping @MainActor @Sendable (Double) -> Void) async throws -> AssistantUpload {
        try await client.stageAssistantFile(url, progress: progress)
    }

    func discardUpload(_ id: UUID) async {
        await client.discardAssistantFile(id)
    }

    func status() async throws -> AssistantServerStatus { try await client.assistantStatus() }

    func conversations() async throws -> [AssistantConversationSummary] { try await client.assistantConversations() }

    func conversation(id: UUID) async throws -> AssistantConversationDetail {
        try await client.assistantConversation(id: id)
    }

    func modelMenu() async throws -> AssistantModelMenu {
        try await client.send(AssistantModelMenu.self, path: "/api/assistant/chat-models",
                              queryItems: [URLQueryItem(name: "includeCatalog", value: "true")])
    }

    func tasks() async throws -> [AssistantTaskSummary] {
        try await client.send([AssistantTaskSummary].self, path: "/api/assistant/tasks", queryItems: client.assistantVisibility)
    }

    func transition(_ action: AssistantTaskAction, runID: UUID) async throws {
        let path = "/api/assistant/runs/\(runID.uuidString.lowercased())"
        switch action {
        case .pause: try await client.sendExpectingNoContent(path: path + "/pause", method: "POST")
        case .resume: try await client.sendExpectingNoContent(path: path + "/resume", method: "POST", queryItems: client.assistantVisibility)
        case .cancel: try await cancel(runID: runID)
        }
    }

    func decide(_ decision: AssistantDecision, proposalID: UUID) async throws -> AssistantProposal {
        let path = "/api/assistant/proposals/\(proposalID.uuidString.lowercased())"
        if decision == .undo {
            return try await client.send(AssistantProposal.self, path: path + "/undo", method: "POST", queryItems: client.assistantVisibility)
        }
        return try await client.send(AssistantProposal.self, path: path + "/decision", method: "POST", queryItems: client.assistantVisibility,
                                     body: ["approve": decision == .approve])
    }

    func usage() async throws -> AssistantUsageReport {
        try await client.send(AssistantUsageReport.self, path: "/api/assistant/usage")
    }

    func monitors(showsNsfw: Bool) async throws -> [AssistantSeriesMonitor] {
        try await client.send([AssistantSeriesMonitor].self, path: "/api/series-optimization",
                              queryItems: [URLQueryItem(name: "showNsfw", value: String(showsNsfw && client.allowsNsfwContent))])
    }

    func deleteConversation(id: UUID) async throws { try await client.deleteAssistantConversation(id: id) }

    func send(
        conversationID: UUID?,
        text: String,
        context: [AssistantContext],
        showsNsfw: Bool,
        model: AssistantModelChoice?,
        extended: Bool, attachments: [AssistantAttachment] = []
    ) async throws -> AsyncThrowingStream<AssistantStreamChunk, Error> {
        let body = AssistantChatRequest(
            conversationId: conversationID,
            text: text,
            context: AssistantContextReference(context),
            showNsfw: showsNsfw && client.allowsNsfwContent, model: model, extended: extended,
            attachments: attachments.isEmpty ? nil : attachments
        )
        return try await stream(try client.assistantChatRequest(body))
    }

    func resume(runID: UUID) async throws -> AsyncThrowingStream<AssistantStreamChunk, Error> {
        try await stream(try client.assistantRunStreamRequest(runID: runID))
    }

    func cancel(runID: UUID) async throws { try await client.cancelAssistantRun(id: runID) }

    func requestWanted(entityID: UUID) async throws { try await client.commitEntityRequest(entityID: entityID) }

    private func stream(_ request: URLRequest) async throws -> AsyncThrowingStream<AssistantStreamChunk, Error> {
        let (lines, response) = try await streamer.lines(for: request)
        guard let http = response as? HTTPURLResponse else { throw PrismediaAPIError.invalidResponse }
        guard 200..<300 ~= http.statusCode else {
            var body = ""
            for try await line in lines { body += line }
            _ = try PrismediaAPIClient.validated(Data(body.utf8), response)
            throw PrismediaAPIError.invalidResponse
        }
        return AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    for try await line in lines {
                        guard let payload = AssistantEventStreamParser.payload(of: line),
                            let chunk = AssistantEventStreamParser.chunk(from: payload)
                        else { continue }
                        continuation.yield(chunk)
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}
