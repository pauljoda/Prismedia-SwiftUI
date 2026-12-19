import Foundation

/// One saved conversation in the history list.
public struct AssistantConversationSummary: Decodable, Hashable, Sendable, Identifiable {
    public let id: UUID
    public let title: String
    public let updatedAt: Date
}
