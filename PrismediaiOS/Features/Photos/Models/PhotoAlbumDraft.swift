import Foundation

/// A smart album as it is being made or changed.
struct PhotoAlbumDraft: Hashable, Sendable {
    /// The album being changed, or nil for a new one.
    var id: UUID?
    var title = ""
    var rules = PhotoRuleGroup()
    /// Whether everyone in the household sees the album.
    var isShared = false
    // What else the server keeps about a collection. It replaces everything at once, so these go back unchanged.
    var description: String?
    var mode = CollectionMode.dynamic
    var coverMode: String?
    var coverItemID: UUID?
    var isNsfw = false

    var isReady: Bool { !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && rules.isReady }
}
