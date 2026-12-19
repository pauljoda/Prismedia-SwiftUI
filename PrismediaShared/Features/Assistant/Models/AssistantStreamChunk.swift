import Foundation

/// One AI SDK UI message stream chunk that the app acts on. Unknown chunk types are ignored.
public enum AssistantStreamChunk: Hashable, Sendable {
    case start(messageID: String?, conversationID: UUID?, runID: UUID?)
    case textStart(id: String)
    case textDelta(id: String, delta: String)
    case toolInput(id: String, tool: String, input: JSONValue?)
    case toolOutput(id: String, output: JSONValue?)
    case toolError(id: String, errorText: String)
    case data(type: String, id: String?, data: JSONValue)
    case error(String)
    case finish
}
