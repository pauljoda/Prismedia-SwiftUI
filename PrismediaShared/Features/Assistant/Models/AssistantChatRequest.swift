import Foundation

/// Sends one chat message.
struct AssistantChatRequest: Encodable, Sendable {
    let conversationId: UUID?
    let text: String
    let context: AssistantContextReference?
    let showNsfw: Bool
    var model: AssistantModelChoice?
    var extended = false
    var attachments: [AssistantAttachment]?
}
