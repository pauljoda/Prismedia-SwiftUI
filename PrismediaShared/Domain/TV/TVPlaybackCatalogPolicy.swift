import Foundation

/// Television is a playback catalog, not an acquisition or management surface.
/// Container availability is projected by the server from its structural descendants.
enum TVPlaybackCatalogPolicy {
    static let videoKinds: Set<EntityKind> = [.movie, .video, .videoEpisode, .videoSeason, .videoSeries]
    static let musicKinds: [EntityKind] = [.musicArtist, .audioLibrary, .audioTrack]

    static let relatedKinds = videoKinds.sorted { $0.rawValue < $1.rawValue } + [.gallery] + musicKinds
    static let profileKinds: Set<EntityKind> = [.person, .studio, .tag]

    static func accepts(_ item: EntityThumbnail) -> Bool {
        item.hasSourceMedia && (item.kind == .gallery || videoKinds.contains(item.kind) || musicKinds.contains(item.kind))
    }

    /// Images are available inside a gallery only. Personal photos never become a TV library or search result.
    static func accepts(_ item: EntityThumbnail, in query: EntityListQuery) -> Bool {
        if query.kind == .image { return item.kind == .image && item.hasSourceMedia && item.parentKind == .gallery }
        return accepts(item)
    }
}
