import Foundation

/// Tag choices are mutually exclusive. Moving a tag to Add removes it from Remove and vice versa.
struct BulkEditDraft {
    var additions: [EntityThumbnail] = []
    var removals: [EntityThumbnail] = []
    var markOrganized = false

    var changes: BulkEditChanges {
        BulkEditChanges(addTagIDs: additions.map(\.id), removeTagIDs: removals.map(\.id), markOrganized: markOrganized)
    }

    mutating func select(_ tags: [EntityThumbnail], adding: Bool) {
        let selected = Set(tags.map(\.id))
        if adding {
            additions = tags
            removals.removeAll { selected.contains($0.id) }
        } else {
            removals = tags
            additions.removeAll { selected.contains($0.id) }
        }
    }
}
