import Foundation

/// Whether one presentation host is still on screen. The fold replaces the shell, and the outgoing
/// host's sheet reports a dismissal as it goes; only a host that is still showing may treat that
/// as the person closing the chat.
@MainActor
final class AssistantHostLifetime {
    var isActive = true
}
