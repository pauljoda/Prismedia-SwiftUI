import Foundation

/// The server resolves the closest ancestor once, even if a local override is currently active.
struct VisualFilterState: Decodable, Equatable, Sendable {
    let entityId: UUID
    let canEdit: Bool
    let own: VisualFilterProfile?
    let inherited: VisualFilterProfile?
    let effective: VisualFilterProfile?
}
