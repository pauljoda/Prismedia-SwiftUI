import Foundation

/// Opening order captured once, even when a fold rebuilds the underlying detail view.
struct MusicPlaylistEditRequest: Identifiable {
    let id: UUID
    let tracks: [MusicTrack]
}
