import Foundation

#if DEBUG
    /// In-memory Collection creation for previews. It never touches the network.
    struct CollectionCreationPreviewService: MusicPlaylistWriting {
        func addToCollection(collectionID: UUID, items: [CollectionEntityReference]) async throws -> Int { items.count }

        func fetchCollectionItems(collectionID: UUID) async throws -> [EntityThumbnail] { [] }

        func createCollection(from draft: CollectionDraft) async throws -> EntityThumbnail {
            EntityThumbnail(
                id: UUID(uuidString: "44444444-4444-4444-4444-444444444444")!,
                kind: .collection,
                title: draft.trimmedTitle,
                isNsfw: draft.isNsfw
            )
        }
    }
#endif

#if DEBUG
    extension CollectionCreationPreviewService: MusicPlaylistEditing {
        func collectionMembership(collectionID: UUID) async throws -> CollectionItemsResponse {
            let tracks = await MusicPreviewData.tracks
            return CollectionItemsResponse(items: tracks.map { track in
                CollectionItemResponse(
                    id: track.id,
                    entityID: track.id,
                    entity: EntityThumbnail(id: track.id, kind: .audioTrack, title: track.title)
                )
            })
        }

        func reorderPlaylist(collectionID: UUID, memberIDs: [UUID]) async throws -> Bool { true }
        func removeCollectionItem(collectionID: UUID, itemID: UUID) async throws -> Bool { true }
    }
#endif
