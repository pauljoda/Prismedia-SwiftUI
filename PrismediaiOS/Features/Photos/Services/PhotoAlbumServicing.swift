import Foundation

/// Albums and the trips that could become one.
protocol PhotoAlbumServicing: Sendable {
    /// Every album the person may open, by title.
    func albums() async throws -> [PhotoAlbum]
    func album(_ id: UUID) async throws -> PhotoAlbum
    /// Applies the rules of a smart album again and returns whether that changed which photos it holds.
    func refreshAlbum(_ id: UUID) async throws -> Bool
    func createAlbum(named title: String, isShared: Bool) async throws -> UUID
    func renameAlbum(_ album: PhotoAlbum, to title: String) async throws
    /// Deletes the album. Its photos stay.
    func deleteAlbum(_ id: UUID) async throws
    func addPhotos(_ photoIDs: [UUID], to albumID: UUID) async throws
    func removePhotos(_ photoIDs: [UUID], from albumID: UUID) async throws
    /// Trips found in the photos, newest first.
    func trips() async throws -> [PhotoTrip]
    func createAlbum(from trip: PhotoTrip, named title: String) async throws -> UUID
    /// Stops suggesting a trip as an album, or suggests it again.
    func setDismissed(_ isDismissed: Bool, trip: PhotoTrip) async throws
}
