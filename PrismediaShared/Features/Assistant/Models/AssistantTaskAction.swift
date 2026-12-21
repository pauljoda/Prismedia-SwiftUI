import Foundation

/// Available task transitions on the server.
public enum AssistantTaskAction: Sendable {
    case pause, resume, cancel
}
