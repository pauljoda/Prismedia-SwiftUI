import Foundation

/// Server access the assistant chat needs.
@MainActor
public protocol AssistantServicing {
    func status() async throws -> AssistantServerStatus
    func conversations() async throws -> [AssistantConversationSummary]
    func conversation(id: UUID) async throws -> [AssistantMessage]
    func deleteConversation(id: UUID) async throws
    /// Sends a message and streams the reply's chunks.
    func send(
        conversationID: UUID?,
        text: String,
        context: AssistantContext?,
        showsNsfw: Bool
    ) async throws -> AsyncThrowingStream<AssistantStreamChunk, Error>
    /// Streams a run's reply again from the start.
    func resume(runID: UUID) async throws -> AsyncThrowingStream<AssistantStreamChunk, Error>
    func cancel(runID: UUID) async throws
    /// Searches for a wanted episode the library already tracks.
    func requestWanted(entityID: UUID) async throws
}
