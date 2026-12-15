import Foundation

/// In-memory checkpoint. Only confirmed items leave the pending queue.
/// The operation ID survives retries, lost responses and the transition to undo.
struct BulkEditBatch: Equatable, Sendable {
    let operationID = UUID()
    let changes: BulkEditChanges
    private var pending: ArraySlice<BulkEditTarget> = []
    private var changed: [BulkEditTarget] = []
    private(set) var skippedCount: Int
    private(set) var unchangedCount: Int
    private(set) var undoneCount = 0
    private(set) var isUndo = false
    private(set) var errorMessage: String?
    private(set) var wasCancelled = false

    init(preview: BulkEditPreview, changes: BulkEditChanges) {
        self.changes = changes
        skippedCount = preview.skippedCount
        unchangedCount = preview.unchangedCount
        guard changes == preview.changes, changes.isValid, preview.items.allSatisfy(\.isValid) else {
            errorMessage = BulkEditError.invalidPreview.localizedDescription
            return
        }
        for item in preview.items where item.willChange {
            if let revision = item.revision {
                pending.append(BulkEditTarget(entityID: item.entityID, revision: revision))
            }
        }
    }

    var pendingCount: Int { pending.count }
    var changedCount: Int { changed.count }
    var canUndo: Bool { !isUndo && pending.isEmpty && !changed.isEmpty }
    var canRetry: Bool { !pending.isEmpty }
    var hasHistory: Bool { canRetry || canUndo }
    var next: BulkEditTarget? { pending.first }

    mutating func startUndo() {
        guard canUndo else { return }
        isUndo = true
        pending = changed[...]
        changed = []
    }

    mutating func resume() {
        errorMessage = nil
        wasCancelled = false
    }

    mutating func interrupt(_ error: Error) {
        wasCancelled = Task.isCancelled || error is CancellationError || (error as? URLError)?.code == .cancelled
        errorMessage = wasCancelled ? "Stopped. Retry to confirm the remaining items." : error.localizedDescription
    }

    mutating func acknowledge(_ result: BulkEditResult) throws {
        guard !(result.changed && result.skipped), let target = pending.popFirst() else {
            throw BulkEditError.invalidResult
        }
        if result.skipped { skippedCount += 1 }
        else if !result.changed { unchangedCount += 1 }
        else if isUndo { undoneCount += 1 }
        else { changed.append(target) }
    }
}
