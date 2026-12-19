import Foundation

extension PrismediaAPIClient {
    /// Whether the server's assistant is available, and how it is configured.
    public func assistantStatus() async throws -> AssistantServerStatus {
        try await send(AssistantServerStatus.self, path: "/api/assistant/status")
    }

    /// The signed-in person's conversations, most recent first.
    public func assistantConversations() async throws -> [AssistantConversationSummary] {
        try await send([AssistantConversationSummary].self, path: "/api/assistant/conversations")
    }

    /// One conversation with its messages.
    public func assistantConversation(id: UUID) async throws -> AssistantConversationDetail {
        try await send(AssistantConversationDetail.self, path: "/api/assistant/conversations/\(id.uuidString.lowercased())")
    }

    /// Deletes one conversation.
    public func deleteAssistantConversation(id: UUID) async throws {
        try await sendExpectingNoContent(path: "/api/assistant/conversations/\(id.uuidString.lowercased())", method: "DELETE")
    }

    /// Stops a run. Work already recorded is kept.
    public func cancelAssistantRun(id: UUID) async throws {
        try await sendExpectingNoContent(path: "/api/assistant/runs/\(id.uuidString.lowercased())/cancel", method: "POST")
    }

    /// The request that sends a message and streams the reply.
    func assistantChatRequest(_ body: AssistantChatRequest) throws -> URLRequest {
        try eventStreamRequest(path: "/api/assistant/chat", method: "POST", body: body)
    }

    /// The request that resumes a run's reply from the start.
    func assistantRunStreamRequest(runID: UUID) throws -> URLRequest {
        try eventStreamRequest(path: "/api/assistant/runs/\(runID.uuidString.lowercased())/stream")
    }
}
