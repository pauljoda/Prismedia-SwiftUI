import Foundation

extension PrismediaAPIClient {
    private var bulkEditVisibility: [URLQueryItem] {
        [URLQueryItem(name: "hideNsfw", value: String(!allowsNsfwContent))]
    }

    func previewBulkEdit(ids: [UUID], changes: BulkEditChanges) async throws -> [BulkEditPreviewItem] {
        try await send(
            BulkEditPreviewResponse.self, path: "/api/entities/bulk-edit/preview", method: "POST",
            queryItems: bulkEditVisibility, body: BulkEditRequest(preview: ids, changes: changes)
        ).items
    }

    func submitBulkEdit(_ batch: BulkEditBatch, target: BulkEditTarget) async throws -> BulkEditResult {
        try await send(
            BulkEditResult.self,
            path: batch.isUndo ? "/api/entities/bulk-edit/undo" : "/api/entities/bulk-edit/apply",
            method: "POST", queryItems: bulkEditVisibility, body: BulkEditRequest(batch: batch, target: target)
        )
    }
}
