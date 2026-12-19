import Foundation

/// Progress of one tool step.
public enum AssistantToolStepState: Hashable, Sendable {
    case running
    case done
    case failed
}
