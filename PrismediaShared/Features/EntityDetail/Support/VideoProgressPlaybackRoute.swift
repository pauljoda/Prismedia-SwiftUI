enum VideoProgressPlaybackRoute {
    static func link(for episode: EntityDetail, parentKind: EntityKind = .videoSeason) -> EntityLink? {
        guard episode.kind == .videoEpisode,
            episode.hasSourceMedia
        else { return nil }

        let images: EntityImagesCapability? = episode.capability()
        let playback: EntityConsumptionCapability? = episode.capability()
        let thumbnail = EntityThumbnail(
            id: episode.id,
            kind: episode.kind,
            title: episode.title,
            parentEntityID: episode.parentEntityID,
            parentKind: episode.parentEntityID == nil ? nil : parentKind,
            sortOrder: episode.sortOrder,
            coverURL: images?.coverURL,
            coverThumbURL: images?.thumbnailURL,
            coverThumb2xURL: images?.thumbnail2xURL,
            hasSourceMedia: episode.hasSourceMedia,
            resumeSeconds: playback?.resumableSeconds,
            accessCount: playback?.accessCount
        )

        return EntityLink(thumbnail: thumbnail, intent: .playback)
    }
}
