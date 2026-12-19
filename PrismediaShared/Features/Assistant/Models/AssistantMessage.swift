import Foundation

/// One chat message as the person sees it: their text, or a reply built from streamed parts.
public struct AssistantMessage: Identifiable, Hashable, Sendable {
    public let id: String
    public let role: AssistantMessageRole
    public var parts: [AssistantMessagePart]
    /// The run that produced a reply, used to resume or stop it.
    public var runID: UUID?

    public init(id: String, role: AssistantMessageRole, parts: [AssistantMessagePart] = [], runID: UUID? = nil) {
        self.id = id
        self.role = role
        self.parts = parts
        self.runID = runID
    }
}
