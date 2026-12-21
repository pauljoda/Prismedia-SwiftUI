import Foundation

/// A saved conversation with its messages.
public struct AssistantConversationDetail: Decodable, Sendable {
    public let id: UUID
    public let model: AssistantModelChoice?
    public let title: String
    public let messages: [AssistantConversationMessage]
}
