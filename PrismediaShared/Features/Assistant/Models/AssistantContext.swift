import Foundation

/// What the person was looking at when they opened the assistant. Shown as a removable chip.
public struct AssistantContext: Hashable, Sendable {
    public let entityID: UUID
    public let title: String?
    public let positionSeconds: Double?

    public init(entityID: UUID, title: String?, positionSeconds: Double? = nil) {
        self.entityID = entityID
        self.title = title
        self.positionSeconds = positionSeconds
    }
}
