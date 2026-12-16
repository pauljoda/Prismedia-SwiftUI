import Foundation

/// Pure hierarchy projection used by the tvOS series and season surfaces.
/// Keeping ordering and selection recovery outside SwiftUI makes focus order
/// deterministic even when the server returns children in a different order.
enum TVSeasonsPresentation {
    static func seasons(in series: EntityDetail) -> [EntityThumbnail] {
        guard series.kind == .videoSeries else { return [] }
        return orderedChildren(of: .videoSeason, in: series)
    }

    /// A mixed series can own both seasons and loose episodes. Keep loose episodes reachable
    /// even when a season advertised as playable turns out to have no available children.
    static func episodeGroups(in series: EntityDetail) -> [EntityThumbnail] {
        guard series.kind == .videoSeries else { return [] }
        var groups = seasons(in: series)
        let loose = episodes(in: series)
        if !loose.isEmpty {
            groups.append(EntityThumbnail(
                id: series.id, kind: series.kind, title: groups.isEmpty ? "Episodes" : "Other Episodes",
                hasSourceMedia: true, progress: loose.allSatisfy(\.isFinished) ? 1 : nil
            ))
        }
        return groups
    }

    static func playbackOrder(_ groups: [EntityThumbnail], fromStart: Bool) -> [EntityThumbnail] {
        guard !fromStart else { return groups }
        return groups.filter { !$0.isFinished } + groups.filter(\.isFinished)
    }

    static func episodes(in season: EntityDetail) -> [EntityThumbnail] {
        guard season.kind == .videoSeason || season.kind == .videoSeries else { return [] }
        return EntitySharedSourceEpisodePresentation.coalesced(
            orderedChildren(of: .videoEpisode, in: season)
        )
    }

    /// A cursor is scoped to the supplied hierarchy. Never resume a missing or unrelated episode.
    static func preferredEpisode(in container: EntityDetail, preferredID: UUID? = nil) -> EntityThumbnail? {
        let available = episodes(in: container)
        let progress: EntityProgressCapability? = container.capability()
        if let preferredID, let routed = available.first(where: { $0.representsEpisode(id: preferredID) }) {
            return routed
        }
        if progress?.completedAt != nil { return available.first }
        if let cursor = progress?.currentEntityID,
            let match = available.first(where: { !$0.isFinished && $0.representsEpisode(id: cursor) })
        {
            return match
        }
        return available.first(where: { ($0.resumeSeconds ?? 0) > 0 && !$0.isFinished })
            ?? available.first(where: { !$0.isFinished }) ?? available.first
    }

    static func paletteArtworkPath(
        series: EntityDetail?,
        season: EntityDetail?,
        selectedSeasonID: UUID?,
        episode: EntityThumbnail? = nil
    ) -> String? {
        let loadedSeasonPath = season.flatMap { detail -> String? in
            guard detail.kind == .videoSeason,
                detail.id == selectedSeasonID
            else { return nil }
            return artworkPath(in: detail)
        }
        let seasonThumbnailPath = series.flatMap { detail in
            seasons(in: detail)
                .first { $0.id == selectedSeasonID }?
                .bestCoverPath
        }
        let seriesPath = series.flatMap(artworkPath)
        return loadedSeasonPath
            ?? seasonThumbnailPath
            ?? seriesPath
            ?? episode?.bestCoverPath
    }

    static func selectedSeasonID(
        preferredID: UUID?,
        seasons: [EntityThumbnail]
    ) -> UUID? {
        if let preferredID, seasons.contains(where: { $0.id == preferredID }) {
            return preferredID
        }
        return seasons.first?.id
    }

    static func adjacentSeasons(
        selectedID: UUID?,
        seasons: [EntityThumbnail]
    ) -> (previous: EntityThumbnail?, next: EntityThumbnail?) {
        guard let selectedID,
            let selectedIndex = seasons.firstIndex(where: { $0.id == selectedID })
        else { return (nil, nil) }

        let previous = selectedIndex > seasons.startIndex ? seasons[selectedIndex - 1] : nil
        let nextIndex = selectedIndex + 1
        let next = nextIndex < seasons.endIndex ? seasons[nextIndex] : nil
        return (previous, next)
    }

    static func routeEpisode(
        from link: EntityLink?,
        episodes: [EntityThumbnail]
    ) -> EntityThumbnail? {
        guard link?.intent == .playback,
            link?.kind == .videoEpisode,
            let episodeID = link?.entityID
        else { return nil }
        return episodes.first { $0.representsEpisode(id: episodeID) }
    }

    static func episodeSelection(
        episodeID: UUID,
        intent: TVEpisodeSelectionIntent,
        isDetailCached: Bool
    ) -> TVEpisodeSelectionDecision {
        TVEpisodeSelectionDecision(
            episodeID: episodeID,
            shouldPrewarmDetail: !isDetailCached,
            shouldPresentFullscreen: intent == .activate
        )
    }

    private static func orderedChildren(
        of kind: EntityKind,
        in detail: EntityDetail
    ) -> [EntityThumbnail] {
        let children = detail.childrenByKind
            .filter { $0.kind == kind }
            .flatMap(\.entities)
            .filter(\.hasSourceMedia)

        return children.enumerated().sorted { lhs, rhs in
            let lhsOrder = lhs.element.sortOrder ?? Int.max
            let rhsOrder = rhs.element.sortOrder ?? Int.max
            return lhsOrder == rhsOrder ? lhs.offset < rhs.offset : lhsOrder < rhsOrder
        }.map(\.element)
    }

    private static func artworkPath(in detail: EntityDetail) -> String? {
        let images: EntityImagesCapability? = detail.capability()
        let preferredKinds = ["poster", "thumbnail", "cover", "backdrop"]
        let itemPath = images?.items
            .first { preferredKinds.contains($0.kind) && nonempty($0.path) != nil }
            .flatMap { nonempty($0.path) }
        return itemPath
            ?? nonempty(images?.coverURL)
            ?? nonempty(images?.thumbnail2xURL)
            ?? nonempty(images?.thumbnailURL)
    }

    private static func nonempty(_ path: String?) -> String? {
        guard let path = path?.trimmingCharacters(in: .whitespacesAndNewlines),
            !path.isEmpty
        else { return nil }
        return path
    }
}
