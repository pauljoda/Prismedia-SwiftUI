import Foundation

/// Unavailable entries have no display name. Only a planned change requires a revision.
struct BulkEditPreviewItem: Decodable, Identifiable, Equatable, Sendable {
    let entityID: UUID
    let revision: String?
    let willChange: Bool
    let skipped: Bool
    let title: String?
    var id: UUID { entityID }

    private enum CodingKeys: String, CodingKey {
        case entityID = "entityId"
        case revision, willChange, skipped, title
    }

    var isValid: Bool {
        guard willChange else { return true }
        guard !skipped, let revision, revision.utf16.count <= 64 else { return false }
        return !revision.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}
