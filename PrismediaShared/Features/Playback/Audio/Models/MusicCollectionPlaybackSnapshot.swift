import Foundation

public struct MusicCollectionPlaybackSnapshot: Equatable, Sendable {
    public let sections: [MusicTrackSection]
    public let tracks: [MusicTrack]

    /// Artist, album and individual members can resolve to the same recording.
    /// Present it once, at its first position, so a row always starts that exact song.
    public let playlistTracks: [MusicTrack]

    /// Only complete, direct track lists can be reordered without moving hidden or expanded members.
    let hasDirectTrackOrder: Bool

    public init(sections: [MusicTrackSection], directTrackIDs: [UUID]? = nil) {
        self.sections = sections
        tracks = sections.flatMap(\.tracks)
        let distinct = MusicEntityProjection.uniqueTracks(tracks)
        playlistTracks = distinct
        hasDirectTrackOrder = !distinct.isEmpty && directTrackIDs == distinct.map(\.id)
    }
}
