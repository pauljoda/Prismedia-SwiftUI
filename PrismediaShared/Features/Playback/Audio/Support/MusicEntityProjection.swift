import Foundation

public enum MusicEntityProjection {
    static func canQueue(_ item: EntityThumbnail) -> Bool {
        (item.kind == .audioTrack || item.kind == .audio)
            && !item.isWanted && item.sourceMediaAvailability != false
    }

    static func artistAlbums(_ artist: EntityDetail) -> [EntityThumbnail] {
        var seen = Set<UUID>()
        return (artist.childrenByKind + artist.relationships).flatMap(\.entities)
            .filter { $0.kind == .audioLibrary && seen.insert($0.id).inserted }
    }

    static func artistTracks(_ artist: EntityDetail) -> [MusicTrack] {
        let children = (artist.childrenByKind + artist.relationships).flatMap(\.entities)
        return children.filter(canQueue)
            .map { MusicTrack(thumbnail: $0, artist: artist.title, artistID: artist.id) }
    }

    static func uniqueTracks(_ tracks: [MusicTrack]) -> [MusicTrack] {
        var seen = Set<UUID>()
        return tracks.filter { $0.isPlayable && seen.insert($0.id).inserted }
    }

    public static func tracks(in detail: EntityDetail, artist: String? = nil) -> [MusicTrack] {
        let projectedArtistEntity = detail.relationships
            .first { $0.kind == .musicArtist || $0.kind == .person }?
            .entities.first
        let projectedArtist =
            artist
            ?? projectedArtistEntity?.title
        if detail.kind == .audioTrack {
            guard detail.hasSourceMedia,
                detail.capability(EntityFlagsCapability.self)?.isWanted != true
            else { return [] }
            return [MusicTrack(
                id: detail.id,
                title: detail.title,
                artist: projectedArtist,
                artworkPath: detail.capability(EntityImagesCapability.self)?.coverURL
            )]
        }
        let projectedArtistID = detail.parentEntityID
            ?? detail.relationships.first { $0.kind == .musicArtist }?.entities.first?.id
        let artwork = detail.capabilities.compactMap { capability -> EntityImagesCapability? in
            guard case .images(let images) = capability else { return nil }
            return images
        }.first.flatMap { images in
            images.items.first { ["cover", "poster", "thumbnail"].contains($0.kind) }?.path ?? images.coverURL ?? images
                .thumbnail2xURL ?? images.thumbnailURL
        }
        let tracks = (detail.childrenByKind + detail.relationships).flatMap(\.entities)
            .filter(canQueue)
            .map {
                MusicTrack(
                    thumbnail: $0,
                    album: detail.title,
                    albumID: detail.id,
                    artist: projectedArtist,
                    artistID: projectedArtistID,
                    artworkPath: artwork
                )
            }
            .sorted { ($0.discNumber ?? 0, $0.sortOrder) < ($1.discNumber ?? 0, $1.sortOrder) }
        return uniqueTracks(tracks)
    }

    public static func tracks(
        in album: EntityThumbnail,
        children: [EntityThumbnail],
        artist: String? = nil
    ) -> [MusicTrack] {
        children
            .filter(canQueue)
            .map {
                MusicTrack(
                    thumbnail: $0,
                    album: album.title,
                    albumID: album.id,
                    artist: artist,
                    artistID: album.parentEntityID,
                    artworkPath: album.bestCoverPath
                )
            }
            .sorted { ($0.discNumber ?? 0, $0.sortOrder) < ($1.discNumber ?? 0, $1.sortOrder) }
    }

    public static func libraryTracks(
        _ tracks: [EntityThumbnail], albumsByID: [UUID: EntityThumbnail], artistsByID: [UUID: EntityThumbnail]
    ) -> [MusicTrack] {
        tracks.filter(canQueue).map { track in
            let album = track.parentEntityID.flatMap { albumsByID[$0] }
            let artist = album?.parentEntityID.flatMap { artistsByID[$0] }
            return MusicTrack(
                thumbnail: track,
                album: album?.title,
                albumID: album?.id,
                artist: artist?.title,
                artistID: artist?.id,
                artworkPath: album?.bestCoverPath
            )
        }
    }
}
