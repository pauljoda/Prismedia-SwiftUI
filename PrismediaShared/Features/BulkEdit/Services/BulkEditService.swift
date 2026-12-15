import Foundation

/// The authenticated API verifies administrator privileges, library access and each revision.
struct BulkEditService: Sendable {
    private static let previewLimit = 200
    let client: PrismediaAPIClient

    /// Validate all chunks before offering Apply. Keep the selection order across requests.
    func preview(ids: [UUID], changes: BulkEditChanges) async throws -> BulkEditPreview {
        guard changes.isValid else { throw BulkEditError.invalidChanges }
        guard !ids.isEmpty, !ids.contains(BulkEditChanges.emptyID) else { throw BulkEditError.invalidSelection }
        var seen = Set<UUID>()
        let selection = ids.filter { seen.insert($0).inserted }
        var result: [BulkEditPreviewItem] = []
        for start in stride(from: 0, to: selection.count, by: Self.previewLimit) {
            try Task.checkCancellation()
            let chunk = Array(selection[start...].prefix(Self.previewLimit))
            let items = try await client.previewBulkEdit(ids: chunk, changes: changes)
            try Task.checkCancellation()
            guard items.count == chunk.count else { throw BulkEditError.invalidPreview }
            var entries: [UUID: BulkEditPreviewItem] = [:]
            for item in items {
                guard item.isValid, entries[item.entityID] == nil else { throw BulkEditError.invalidPreview }
                entries[item.entityID] = item
            }
            for id in chunk {
                guard let item = entries[id] else { throw BulkEditError.invalidPreview }
                result.append(item)
            }
        }
        return BulkEditPreview(items: result, changes: changes)
    }

    /// Checkpoint before the first request and after each acknowledgement.
    /// An interruption retains the in-flight item because its server commit may have succeeded.
    @MainActor
    func run(_ batch: BulkEditBatch, onProgress: @MainActor (BulkEditBatch) -> Void) async -> BulkEditBatch {
        guard batch.canRetry else { return batch }
        var current = batch
        current.resume()
        onProgress(current)
        while let target = current.next {
            do {
                try Task.checkCancellation()
                let result = try await client.submitBulkEdit(current, target: target)
                try current.acknowledge(result)
                onProgress(current)
            } catch {
                current.interrupt(error)
                onProgress(current)
                break
            }
        }
        return current
    }
}
