import Foundation

/// One running or recent task in an accessible conversation.
public struct AssistantTaskSummary: Decodable, Identifiable, Sendable {
    public let runId: UUID
    public let conversationId: UUID
    public let title: String
    public let status: String
    public let pendingApprovals: Int
    public let modelCalls: Int
    public let maxModelCalls: Int
    public let maxToolCalls: Int
    public let steps: [JSONValue]
    public var id: UUID { runId }
}
