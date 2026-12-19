import Foundation

/// The context sent with a message.
struct AssistantContextReference: Encodable, Sendable {
    let entityId: UUID?
    let route: String?
    let positionSeconds: Double?
}
