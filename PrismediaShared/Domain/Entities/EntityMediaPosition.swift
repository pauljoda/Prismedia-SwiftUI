import Foundation

/// Position owned by one navigation entry. The compact and wide shells may recreate their
/// viewers independently, while the entry keeps the selected image and its loaded neighbors.
@MainActor
final class EntityMediaPosition {
    var selectedID: UUID?
    var sequence: EntityMediaSequence?

    nonisolated init() {}
}
