import Foundation

protocol MusicPlaylistEditing: Sendable {
    func collectionMembership(collectionID: UUID) async throws -> CollectionItemsResponse
    func reorderPlaylist(collectionID: UUID, memberIDs: [UUID]) async throws -> Bool
    func removeCollectionItem(collectionID: UUID, itemID: UUID) async throws -> Bool
}

extension PrismediaAPIClient: MusicPlaylistEditing {
    func reorderPlaylist(collectionID: UUID, memberIDs: [UUID]) async throws -> Bool {
        let response = try await send(
            CollectionItemMutationResponse.self,
            path: "/api/collections/\(collectionID.uuidString.lowercased())/items/reorder",
            method: "PATCH",
            body: CollectionReorderItemsRequest(itemIds: memberIDs)
        )
        return response.count >= memberIDs.count
    }
}

extension MusicPlaylistEditing {
    /// A stale or partial membership read must never turn into an order or removal request.
    func apply(
        _ change: MusicPlaylistMutation, collectionID: UUID, displayed: [MusicTrack]
    ) async throws -> [MusicTrack]? {
        let membership = try await collectionMembership(collectionID: collectionID)
        guard let ids = MusicPlaylistMutation.membershipIDs(for: displayed, rows: membership.items) else { return nil }
        switch change {
        case .reorder(let songs):
            let byTrack = Dictionary(uniqueKeysWithValues: zip(displayed.map(\.id), ids))
            let ordered = songs.compactMap { byTrack[$0.id] }
            guard songs.count == ids.count, Set(ordered) == Set(ids),
                try await reorderPlaylist(collectionID: collectionID, memberIDs: ordered)
            else { return nil }
            return songs
        case .remove(let trackID):
            guard let index = displayed.firstIndex(where: { $0.id == trackID }),
                try await removeCollectionItem(collectionID: collectionID, itemID: ids[index])
            else { return nil }
            return displayed.filter { $0.id != trackID }
        }
    }
}
