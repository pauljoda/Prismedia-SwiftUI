import Foundation

protocol PhotoAlbumLoading: Sendable {
    /// Every album the person may open, by title.
    func albums() async throws -> [PhotoAlbum]
    func album(_ id: UUID) async throws -> PhotoAlbum
}
