import Foundation

/// Ordered collection membership. Only the first occurrence of each song can be saved.
struct MusicPlaylistSnapshot: Identifiable, Sendable {
    let id = UUID()
    let tracks: [MusicTrack]
    let includesRepeats: Bool

    var items: [CollectionEntityReference] {
        tracks.map { CollectionEntityReference(entityType: .audioTrack, entityID: $0.id) }
    }

    init(tracks: [MusicTrack]) {
        let playable = tracks.filter(\.isPlayable)
        self.tracks = MusicEntityProjection.uniqueTracks(playable)
        includesRepeats = self.tracks.count < playable.count
    }

    /// Capture the current song and Up Next at the time the user opens the sheet.
    init?(queue: MusicQueue) {
        guard let current = queue.currentTrack else { return nil }
        self.init(tracks: [current] + queue.upNextTracks)
    }
}
