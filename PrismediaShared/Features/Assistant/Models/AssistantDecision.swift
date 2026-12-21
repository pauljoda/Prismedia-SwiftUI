import Foundation

/// Explicit user action for a proposal, including a reversal when permitted.
public enum AssistantDecision: Sendable {
    case approve, decline, undo
}
