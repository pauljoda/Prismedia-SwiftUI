import Foundation
import Observation

/// One administrator's active sheet and latest receipt, shared by Browse and library grids.
/// Drafts do not replace a reversible batch. No private item names are saved to disk.
@MainActor
@Observable
final class BulkEditSession {
    var presentation: BulkEditPresentation?
    var last: BulkEditBatch?

    var hasHistory: Bool { last?.hasHistory == true }
    var interrupted: Bool { last?.canRetry == true }

    nonisolated static func supports(_ item: EntityThumbnail) -> Bool {
        guard let media = EntityKind.movie.definition?.category else { return false }
        return item.kind.definition?.category == media
    }

    func open(_ items: [EntityThumbnail]) {
        guard presentation == nil, !interrupted else { return }
        var seen = Set<UUID>()
        let targets = items.filter { Self.supports($0) && seen.insert($0.id).inserted }
        guard !targets.isEmpty else { return }
        presentation = BulkEditPresentation(items: targets)
    }

    func reopen() {
        guard presentation == nil, hasHistory else { return }
        presentation = BulkEditPresentation(items: [])
    }
}
