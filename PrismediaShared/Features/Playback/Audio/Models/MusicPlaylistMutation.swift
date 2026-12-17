import Foundation

/// A single membership operation. Validate the displayed order before using row IDs from the server.
enum MusicPlaylistMutation {
    case reorder([MusicTrack])
    case remove(UUID)

    static func canEdit(_ configuration: EntityCollectionConfigurationCapability?, snapshot: MusicCollectionPlaybackSnapshot) -> Bool {
        configuration?.canEdit == true && configuration?.mode == CollectionMode.manual.rawValue
            && snapshot.hasDirectTrackOrder
    }

    static func membershipIDs(for tracks: [MusicTrack], rows: [CollectionItemResponse]) -> [UUID]? {
        let ids = rows.compactMap(\.id)
        guard !ids.isEmpty, Set(ids).count == rows.count, Set(tracks.map(\.id)).count == tracks.count,
            rows.allSatisfy({ $0.entity.kind == .audioTrack && ($0.entityID ?? $0.entity.id) == $0.entity.id }),
            rows.map(\.entity.id) == tracks.map(\.id)
        else { return nil }
        return ids
    }
}
