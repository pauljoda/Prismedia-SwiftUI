import Foundation

/// The three POST bodies share the tag delta. Undo sends only the receipt key.
struct BulkEditRequest: Encodable, Sendable {
    let entityIds: [UUID]?
    let operationId: UUID?
    let entityId: UUID?
    let revision: String?
    let addTagIds: [UUID]?
    let removeTagIds: [UUID]?
    let markOrganized: Bool?

    init(preview ids: [UUID], changes: BulkEditChanges) {
        entityIds = ids
        operationId = nil
        entityId = nil
        revision = nil
        addTagIds = changes.addTagIDs
        removeTagIds = changes.removeTagIDs
        markOrganized = changes.markOrganized
    }

    init(batch: BulkEditBatch, target: BulkEditTarget) {
        entityIds = nil
        operationId = batch.operationID
        entityId = target.entityID
        revision = batch.isUndo ? nil : target.revision
        addTagIds = batch.isUndo ? nil : batch.changes.addTagIDs
        removeTagIds = batch.isUndo ? nil : batch.changes.removeTagIDs
        markOrganized = batch.isUndo ? nil : batch.changes.markOrganized
    }
}
