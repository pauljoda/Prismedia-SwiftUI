import Foundation

/// A playlist is an ordinary private, manual collection populated in playback order.
protocol MusicPlaylistWriting: CollectionCreating {
    func addToCollection(collectionID: UUID, items: [CollectionEntityReference]) async throws -> Int
    func fetchCollectionItems(collectionID: UUID) async throws -> [EntityThumbnail]
}

extension PrismediaAPIClient: MusicPlaylistWriting {}
