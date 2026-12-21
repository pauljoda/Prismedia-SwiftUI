import Foundation

/// A specific connection and model. A saved selection must never silently switch billing modes.
public struct AssistantModelChoice: Codable, Hashable, Sendable {
    public let providerId: UUID
    public let model: String
    public var reasoningEffort: String?
}
