import Foundation

/// A staged file. Only explicit, model-specific consent allows its contents off server.
public struct AssistantAttachment: Encodable, Sendable {
    public let id: UUID
    public let shareContent: Bool
}
