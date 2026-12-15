import Foundation

/// A complete selection bound to the exact changes reviewed by the administrator.
struct BulkEditPreview: Equatable, Sendable {
    let items: [BulkEditPreviewItem]
    let changes: BulkEditChanges

    var plannedCount: Int { items.count(where: \.willChange) }
    var skippedCount: Int { items.count(where: \.skipped) }
    var unchangedCount: Int { items.count - plannedCount - skippedCount }
}
