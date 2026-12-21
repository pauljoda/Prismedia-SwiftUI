import Foundation

/// Server access the assistant chat needs.
@MainActor
public protocol AssistantServicing {
    func status() async throws -> AssistantServerStatus
    func conversations() async throws -> [AssistantConversationSummary]
    func conversation(id: UUID) async throws -> AssistantConversationDetail
    func modelMenu() async throws -> AssistantModelMenu
    func tasks() async throws -> [AssistantTaskSummary]
    func transition(_ action: AssistantTaskAction, runID: UUID) async throws
    func decide(_ decision: AssistantDecision, proposalID: UUID) async throws -> AssistantProposal
    func usage() async throws -> AssistantUsageReport
    func monitors(showsNsfw: Bool) async throws -> [AssistantSeriesMonitor]
    func deleteConversation(id: UUID) async throws
    /// Sends a message and streams the reply's chunks.
    func send(
        conversationID: UUID?,
        text: String,
        context: AssistantContext?,
        showsNsfw: Bool,
        model: AssistantModelChoice?,
        extended: Bool
    ) async throws -> AsyncThrowingStream<AssistantStreamChunk, Error>
    /// Streams a run's reply again from the start.
    func resume(runID: UUID) async throws -> AsyncThrowingStream<AssistantStreamChunk, Error>
    func cancel(runID: UUID) async throws
    /// Searches for a wanted episode the library already tracks.
    func requestWanted(entityID: UUID) async throws
}
