import Foundation

/// Orchestrates series and season progress I/O while the detail view owns the
/// transient presentation state.
@MainActor
struct VideoContainerProgressService {
    private let loader: any EntityDetailLoading
    private let mutator: (any EntityProgressMutating)?

    init(
        loader: any EntityDetailLoading,
        mutator: (any EntityProgressMutating)?
    ) {
        self.loader = loader
        self.mutator = mutator
    }

    var canMutate: Bool {
        mutator != nil
    }

    func loadProgressEpisode(for container: EntityDetail) async throws -> EntityDetail? {
        guard Self.supportsProgress(container) else { return nil }
        let progress: EntityProgressCapability? = container.capability()
        let seasons = TVSeasonsPresentation.seasons(in: container)
        if progress?.completedAt == nil, let cursor = progress?.currentEntityID,
            !seasons.isEmpty, !TVSeasonsPresentation.episodes(in: container).contains(where: { $0.representsEpisode(id: cursor) })
        {
            do {
                let episode = try await loader.loadEntity(id: cursor)
                if episode.kind == .videoEpisode, episode.hasSourceMedia,
                    episode.capability(EntityConsumptionCapability.self)?.completedAt == nil,
                    seasons.contains(where: { $0.id == episode.parentEntityID })
                {
                    return episode
                }
            } catch {
                try Task.checkCancellation()
                // A deleted episode can leave a stale series cursor. Fall back to the playable hierarchy.
            }
        }
        let replay = progress?.completedAt != nil
        guard let id = try await targetID(in: container, fromStart: replay) else { return nil }
        let episode = try await loader.loadEntity(id: id)
        return episode.kind == .videoEpisode && episode.hasSourceMedia ? episode : nil
    }

    func toggleCompletion(
        container: EntityDetail,
        presentation: VideoContainerProgressPresentation
    ) async throws -> EntityDetail {
        guard let mutator else { throw VideoContainerProgressError.unavailable }
        return try await mutator.updateProgress(
            id: container.id,
            request: EntityProgressUpdateRequest(
                currentEntityID: presentation.episodeID,
                unit: .item,
                index: presentation.index,
                total: presentation.total,
                mode: nil,
                completed: presentation.status != .completed,
                reset: false
            )
        )
    }

    func startOver(container: EntityDetail) async throws -> EntityDetail {
        guard let mutator else { throw VideoContainerProgressError.unavailable }
        guard let progress: EntityProgressCapability = container.capability(),
            let firstEpisodeID = try await targetID(in: container, fromStart: true)
        else { throw VideoContainerProgressError.missingFirstEpisode }

        return try await mutator.updateProgress(
            id: container.id,
            request: EntityProgressUpdateRequest(
                currentEntityID: firstEpisodeID,
                unit: .item,
                index: 0,
                total: progress.total,
                mode: nil,
                completed: nil,
                reset: true
            )
        )
    }

    private func targetID(in container: EntityDetail, fromStart: Bool) async throws -> UUID? {
        let groups = TVSeasonsPresentation.episodeGroups(in: container)
        if groups.isEmpty {
            return fromStart ? TVSeasonsPresentation.episodes(in: container).first?.id
                : TVSeasonsPresentation.preferredEpisode(in: container)?.id
        }
        if !fromStart, let cursor = container.capability(EntityProgressCapability.self)?.currentEntityID,
            let loose = TVSeasonsPresentation.episodes(in: container).first(where: {
                !$0.isFinished && $0.representsEpisode(id: cursor)
            })
        {
            return loose.id
        }

        var firstPlayable: UUID?
        for group in TVSeasonsPresentation.playbackOrder(groups, fromStart: fromStart) {
            try Task.checkCancellation()
            let detail = group.id == container.id ? container : try await loader.loadEntity(id: group.id)
            guard detail.kind == group.kind, let first = TVSeasonsPresentation.episodes(in: detail).first else { continue }
            if fromStart { return first.id }
            if firstPlayable == nil { firstPlayable = first.id }
            if let episode = TVSeasonsPresentation.preferredEpisode(in: detail), !episode.isFinished {
                return episode.id
            }
        }
        return firstPlayable
    }

    private static func supportsProgress(_ detail: EntityDetail) -> Bool {
        detail.kind == .videoSeries || detail.kind == .videoSeason
    }
}
