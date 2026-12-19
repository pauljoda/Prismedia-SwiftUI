import Foundation

/// What the chat is doing.
public enum AssistantChatPhase: Hashable, Sendable {
    case idle
    case streaming
    case failed(String)
}
