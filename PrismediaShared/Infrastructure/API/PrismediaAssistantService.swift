import Foundation

/// Assistant access over the Prismedia API, streaming replies as server-sent events.
@MainActor
struct PrismediaAssistantService: AssistantServicing {
    let client: PrismediaAPIClient
    var streamer: HTTPLineStreaming = URLSession.shared

    func status() async throws -> AssistantServerStatus { try await client.assistantStatus() }

    func conversations() async throws -> [AssistantConversationSummary] { try await client.assistantConversations() }

    func conversation(id: UUID) async throws -> [AssistantMessage] {
        AssistantHistoryDecoder.messages(from: try await client.assistantConversation(id: id))
    }

    func deleteConversation(id: UUID) async throws { try await client.deleteAssistantConversation(id: id) }

    func send(
        conversationID: UUID?,
        text: String,
        context: AssistantContext?,
        showsNsfw: Bool
    ) async throws -> AsyncThrowingStream<AssistantStreamChunk, Error> {
        let body = AssistantChatRequest(
            conversationId: conversationID,
            text: text,
            context: context.map { AssistantContextReference(entityId: $0.entityID, route: nil, positionSeconds: $0.positionSeconds) },
            showNsfw: showsNsfw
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
