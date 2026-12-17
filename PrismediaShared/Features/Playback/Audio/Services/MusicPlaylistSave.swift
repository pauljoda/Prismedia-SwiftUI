import Foundation

/// Keep the created collection across retries if adding songs fails after creation.
@MainActor
final class MusicPlaylistSave {
    private(set) var collection: EntityThumbnail?

    func save(
        _ playlist: MusicPlaylistSnapshot,
        title: String,
        using writer: any MusicPlaylistWriting
    ) async throws {
        if collection == nil {
            collection = try await writer.createCollection(from: CollectionDraft(title: title))
        }
        guard let collection else { throw PrismediaAPIError.invalidResponse }
        let items = playlist.items
        let count = try await writer.addToCollection(collectionID: collection.id, items: items)
        if count != items.count {
            // A timed-out first submission may already have succeeded. The API
            // skips existing members, so verify the saved order on a short write.
            let saved = try await writer.fetchCollectionItems(collectionID: collection.id)
            guard saved.map(\.id) == items.map(\.entityID) else {
                throw PrismediaAPIError.invalidResponse
            }
        }
    }
}
