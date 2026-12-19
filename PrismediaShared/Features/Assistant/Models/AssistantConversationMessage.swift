import Foundation

/// A stored message as the server returns it, with AI SDK UI message parts.
public struct AssistantConversationMessage: Decodable, Sendable {
    public let id: String
    public let role: String
    public let parts: [JSONValue]
    public let runId: UUID?
    public let runStatus: String?
}
