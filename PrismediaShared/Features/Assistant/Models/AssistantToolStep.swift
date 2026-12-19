import Foundation

/// One tool the assistant called, with what it was given and what it returned.
public struct AssistantToolStep: Hashable, Sendable {
    public let id: String
    /// Tool call name, an `AssistantToolKind` code such as `search_moments`.
    public let tool: String
    public var state: AssistantToolStepState
    public var input: JSONValue?
    public var output: JSONValue?
    public var errorText: String?

    public init(
        id: String,
        tool: String,
        state: AssistantToolStepState,
        input: JSONValue? = nil,
        output: JSONValue? = nil,
        errorText: String? = nil
    ) {
        self.id = id
        self.tool = tool
        self.state = state
        self.input = input
        self.output = output
        self.errorText = errorText
    }
}
