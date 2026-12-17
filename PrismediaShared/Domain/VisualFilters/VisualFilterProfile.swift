import Foundation

/// The source entity and its complete set of saved channel values.
struct VisualFilterProfile: Decodable, Equatable, Sendable {
    let entityId: UUID
    let title: String
    let kind: EntityKind
    let adjustments: VisualAdjustments
}
