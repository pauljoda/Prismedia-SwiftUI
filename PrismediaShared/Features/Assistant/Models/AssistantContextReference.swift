import Foundation

/// The context sent with a message.
struct AssistantContextReference: Encodable, Sendable {
    let entityId: UUID?
    let route: String?
    let positionSeconds: Double?
    let additionalEntityIds: [UUID]

    init?(_ selection: [AssistantContext]) {
        guard let first = selection.first else { return nil }
        entityId = first.entityID
        route = nil
        positionSeconds = first.positionSeconds
        additionalEntityIds = selection.dropFirst().map(\.entityID)
    }
}
