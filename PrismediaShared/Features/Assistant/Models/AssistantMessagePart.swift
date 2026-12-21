import Foundation

/// A piece of a message, in the order it arrived. Mirrors the AI SDK UI message parts the server sends.
public enum AssistantMessagePart: Hashable, Sendable {
    case text(id: String, text: String)
    case tool(AssistantToolStep)
    case evidence(AssistantEvidence)
    case proposal(AssistantProposal)
    case run(AssistantRunInfo)
    case notice(id: String, message: String)
}
