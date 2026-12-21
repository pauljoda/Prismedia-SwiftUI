import Foundation

/// One model on a single connection in the signed-in account’s menu.
public struct AssistantModelOption: Decodable, Identifiable, Sendable {
    public let providerId: UUID
    public let providerName: String
    public let model: String
    public let name: String
    public let reasoningEfforts: [String]
    public let promptPricePerMillion: Double?
    public let completionPricePerMillion: Double?
    public let isDefault: Bool
    public let usesChatGptPlan: Bool?
    public var allowsAttachments: Bool?
    public var capabilitiesKnown: Bool?
    public var capabilities: [String]?
    public var id: AssistantModelChoice { AssistantModelChoice(providerId: providerId, model: model) }
}
