import Foundation

public enum PlayableVideoResolver {
    public static func videoID(
        in detail: EntityDetail,
        sourceThumbnail: EntityThumbnail?
    ) -> UUID? {
        if detail.kind == .movie {
            return movieSource(in: detail, sourceThumbnail: sourceThumbnail)?.id
                ?? (detail.capability(EntityPlayableVideoCapability.self) != nil ? detail.id : nil)
        }
        if let sourceThumbnail,
            sourceThumbnail.hasSourceMedia,
            sourceThumbnail.kind.definition?.mediaQualityFamily == .video,
            sourceBelongsToDetail(sourceThumbnail, detail: detail)
        {
            return sourceThumbnail.id
        }
        return videoID(in: detail)
    }

    public static func videoID(in detail: EntityDetail) -> UUID? {
        if detail.capability(EntityPlayableVideoCapability.self) != nil { return detail.id }
        return movieSource(in: detail, sourceThumbnail: nil)?.id
    }

    /// Prefer the movie's own file unless an owned video was explicitly requested.
    /// A related video (for example a trailer) is not a replacement for a missing movie.
    static func movieSource(in detail: EntityDetail, sourceThumbnail: EntityThumbnail?) -> EntityThumbnail? {
        guard detail.kind == .movie else { return nil }
        func isOwnedVideo(_ item: EntityThumbnail) -> Bool {
            item.kind == .video && item.parentEntityID == detail.id && item.hasSourceMedia && !item.isWanted
        }
        if let sourceThumbnail, isOwnedVideo(sourceThumbnail) { return sourceThumbnail }
        guard detail.capability(EntityPlayableVideoCapability.self) == nil else { return nil }
        let sources = detail.childrenByKind.filter { $0.kind == .video }.flatMap(\.entities).filter(isOwnedVideo)
        return sources.first(where: { !$0.isFinished && ($0.resumeSeconds ?? 0) > 0 }) ?? sources.first
    }

    private static func sourceBelongsToDetail(
        _ source: EntityThumbnail,
        detail: EntityDetail
    ) -> Bool {
        source.id == detail.id || source.parentEntityID == detail.id
    }
}
