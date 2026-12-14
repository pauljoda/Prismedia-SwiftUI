import Foundation

/// Albums and the trips that could become one.
protocol PhotoAlbumServicing: Sendable {
    /// Every album the person may open, by title.
    func albums() async throws -> [PhotoAlbum]
    func album(_ id: UUID) async throws -> PhotoAlbum
    /// Applies the rules of a smart album again and returns whether that changed which photos it holds.
    func refreshAlbum(_ id: UUID) async throws -> Bool
    func createAlbum(named title: String) async throws -> UUID
    /// The rules and settings of a smart album, to change them.
    func draft(of albumID: UUID) async throws -> PhotoAlbumDraft
    /// Makes or changes a smart album, which holds every photo that matches its rules.
    func save(_ draft: PhotoAlbumDraft) async throws -> UUID
    func matches(of rules: PhotoRuleGroup) async throws -> PhotoRuleMatches
    /// Names of people, by which rules know them.
    func people(matching query: String) async throws -> [String]
    func renameAlbum(_ album: PhotoAlbum, to title: String) async throws
    /// Deletes the album. Its photos stay.
    func deleteAlbum(_ id: UUID) async throws
    func addPhotos(_ photoIDs: [UUID], to albumID: UUID) async throws
    func removePhotos(_ photoIDs: [UUID], from albumID: UUID) async throws
    /// Trips found in the photos, newest first.
    func trips() async throws -> [PhotoTrip]
    func createAlbum(from trip: PhotoTrip, named title: String) async throws -> UUID
    /// Calls a trip something else, or by the places visited again.
    func rename(_ trip: PhotoTrip, to name: String?) async throws
    /// Stops suggesting a trip as an album, or suggests it again.
    func setDismissed(_ isDismissed: Bool, trip: PhotoTrip) async throws
}
