import Foundation

/// Frozen tag delta and organization intent used for both preview and every apply attempt.
struct BulkEditChanges: Equatable, Sendable {
    static let maxTags = 200
    static let emptyID = UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0))
    let addTagIDs: [UUID]
    let removeTagIDs: [UUID]
    let markOrganized: Bool

    var isValid: Bool {
        let tags = addTagIDs + removeTagIDs
        return (markOrganized || !tags.isEmpty) && tags.count <= Self.maxTags
            && !tags.contains(Self.emptyID) && Set(tags).count == tags.count
    }
}
