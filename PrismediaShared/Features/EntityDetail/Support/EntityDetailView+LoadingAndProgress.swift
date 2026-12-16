import SwiftUI

extension EntityDetailView {
    func reloadCollectionMembers() async {
        guard case .content(let detail) = state.phase else { return }
        await loadCollectionMembers(for: detail, force: true)
    }

    func loadCollectionMembers(for detail: EntityDetail, force: Bool = false) async {
        guard detail.kind == .collection else {
            collectionMembersState.reset()
            return
        }
        guard
            let request = collectionMembersState.beginLoad(
                collectionID: detail.id,
                force: force
            )
        else { return }

        let outcome = await collectionMembersService.load(collectionID: detail.id)
        collectionMembersState.finishLoad(outcome, request: request)
    }

    func loadDetailIfNeeded() async {
        guard state.needsLoadOnAppearance else { return }
        videoPlaybackPreparation.reset()
        await loadDetail(preservingContent: false)
    }

    @discardableResult
    func loadDetail(
        preservingContent: Bool = true
    ) async -> Bool {
        guard let request = state.beginLoad(preservingContent: preservingContent) else { return false }
        let outcome = await service.load(id: link.entityID)
        let refreshed = state.finishLoad(outcome, request: request)
        #if os(iOS) || os(macOS)
            guard case .content(let detail) = state.phase else { return false }
            await refreshIdentifyAvailability(for: detail)
        #endif
        return refreshed
    }

    func refreshDetailContent() async {
        let progressLoad = bookProgressLoadingState.begin()
        defer { bookProgressLoadingState.finish(progressLoad) }
        await loadDetail()
        #if os(iOS) || os(macOS)
            await refreshAcquisitionStatus()
        #endif
        guard case .content(let refreshedDetail) = state.phase else { return }
        await loadBookAlignment(for: refreshedDetail)
        await loadVideoProgress(for: refreshedDetail)
        await loadReadingState(for: refreshedDetail)
        await loadCollectionMembers(for: refreshedDetail, force: true)
        await loadAudiobook(for: refreshedDetail)
        await loadBookChapters(for: refreshedDetail)
        #if os(iOS) || os(macOS)
            if let currentDetail, currentDetail.id == refreshedDetail.id {
                await promoteLegacyAudiobookProgressIfNeeded(for: currentDetail)
            }
        #endif
    }

    func refreshBookProgressAfterReader(_ progressLoad: Int) async {
        defer { bookProgressLoadingState.finish(progressLoad) }
        guard case .content(let detail) = state.phase else { return }

        await loadDetail()
        guard case .content(let refreshedDetail) = state.phase,
            refreshedDetail.id == detail.id
        else { return }
        if !bookAlignmentState.usesLegacyAlignment {
            // Resume targets are server-owned; the reader's reports moved them. An undecided
            // contract gets another version read.
            await loadBookAlignment(for: refreshedDetail)
        }
        await loadReadingState(for: refreshedDetail)
        await loadBookChapters(for: refreshedDetail)
    }

    func loadVideoProgress(for detail: EntityDetail) async {
        guard detail.kind == .videoSeries || detail.kind == .videoSeason else {
            if videoProgressEpisode != nil {
                videoProgressEpisode = nil
            }
            if videoProgressErrorMessage != nil {
                videoProgressErrorMessage = nil
            }
            return
        }

        do {
            let nextEpisode = try await videoProgressService.loadProgressEpisode(for: detail)
            guard !Task.isCancelled, currentDetail?.id == detail.id else { return }
            if videoProgressEpisode != nextEpisode {
                videoProgressEpisode = nextEpisode
            }
            if videoProgressErrorMessage != nil {
                videoProgressErrorMessage = nil
            }
        } catch is CancellationError {
            return
        } catch {
            if videoProgressEpisode != nil {
                videoProgressEpisode = nil
            }
            let nextMessage = error.localizedDescription
            if videoProgressErrorMessage != nextMessage {
                videoProgressErrorMessage = nextMessage
            }
        }
    }

    func videoProgressCardPresentation(
        for detail: EntityDetail
    ) -> MediaProgressCardPresentation? {
        guard let episode = videoProgressEpisode, dependencies.videoPlaybackService != nil,
            detail.kind == .videoSeries || detail.kind == .videoSeason
        else { return nil }
        let progress = detail.capability(EntityProgressCapability.self)
        let completed = progress?.completedAt != nil
        let seconds = completed ? 0 : episode.capability(EntityConsumptionCapability.self)?.resumableSeconds ?? 0
        let seasonNumber = detail.kind == .videoSeason
            ? detail.sortOrder
            : TVSeasonsPresentation.seasons(in: detail).first { $0.id == episode.parentEntityID }?.sortOrder
        let row = TVSeasonsPresentation.episodes(in: detail).first { $0.representsEpisode(id: episode.id) }
        let position = [
            seasonNumber.map { "S\($0)" },
            row?.sharedEpisodePositionLabel ?? episode.sortOrder.map { "E\($0)" }
        ].compactMap { $0 }.joined()
        let subtitle = [
            position.isEmpty ? nil : position,
            seconds > 0 ? VideoPlaybackPresentation.clockTime(seconds) : nil
        ].compactMap { $0 }.joined(separator: " · ")
        let started = (progress?.consumedPercent ?? 0) > 0 || seconds > 0
        let action = completed ? "Play Again" : seconds > 0 ? "Resume" : started ? "Play Next" : "Play"
        let canChange = videoProgressService.canMutate && (progress?.total ?? 0) > 0
        return MediaProgressCardPresentation(
            kind: .watch,
            status: completed ? .completed : started ? .inProgress : .notStarted,
            percent: completed ? 100 : Int(((progress?.consumedPercent ?? 0) * 100).rounded()),
            positionLabel: subtitle.isEmpty ? nil : subtitle,
            contextLabel: row?.displayTitle ?? episode.title,
            showsResume: true,
            showsStartOver: canChange && started && !completed,
            showsCompletionToggle: canChange && progress?.currentEntityID == episode.id,
            isBusy: isVideoProgressMutating,
            watchAction: action
        )
    }

    func continueVideoProgress() {
        guard let detail = currentDetail, let episode = videoProgressEpisode else { return }
        let direct = episode.parentEntityID == detail.id
        guard let playbackLink = VideoProgressPlaybackRoute.link(
            for: episode, parentKind: direct ? detail.kind : .videoSeason
        ) else { return }
        #if os(iOS)
            playingContainerEpisode = episode
            let completed = detail.capability(EntityProgressCapability.self)?.completedAt != nil
            beginPlayback(playbackLink, startAt: completed ? 0 : playbackLink.sourceThumbnail?.resumeSeconds ?? 0)
        #else
            advancedEntityLink = playbackLink
        #endif
    }

    func toggleVideoProgressCompletion() async {
        guard !isVideoProgressMutating,
            let detail = state.detail,
            let progress: EntityProgressCapability = detail.capability(),
            let presentation = VideoContainerProgressPresentation(
                progress: progress,
                episode: videoProgressEpisode.map(VideoProgressEpisode.init(detail:))
            )
        else { return }

        isVideoProgressMutating = true
        videoProgressErrorMessage = nil
        defer { isVideoProgressMutating = false }

        do {
            let updated = try await videoProgressService.toggleCompletion(
                container: detail,
                presentation: presentation
            )
            state.replaceContent(with: updated)
            videoProgressEpisode = try await videoProgressService.loadProgressEpisode(for: updated)
            dependencies.onEntityMutated()
        } catch is CancellationError {
            return
        } catch {
            videoProgressErrorMessage = error.localizedDescription
        }
    }

    func startVideoProgressOver() async {
        guard !isVideoProgressMutating, let detail = state.detail else { return }

        isVideoProgressMutating = true
        videoProgressErrorMessage = nil
        defer { isVideoProgressMutating = false }

        do {
            let updated = try await videoProgressService.startOver(container: detail)
            state.replaceContent(with: updated)
            videoProgressEpisode = try await videoProgressService.loadProgressEpisode(for: updated)
            dependencies.onEntityMutated()
        } catch is CancellationError {
            return
        } catch {
            videoProgressErrorMessage = error.localizedDescription
        }
    }

    func refreshAfterAcquisitionMutation() async {
        dependencies.onEntityMutated()
        await loadDetail()
        #if os(iOS) || os(macOS)
            await refreshAcquisitionStatus()
        #endif
    }

    #if os(iOS) || os(macOS)
        func refreshAcquisitionStatus() async {
            guard let acquisitionService = dependencies.acquisitionService else { return }
            do {
                let monitorState = try await acquisitionService.loadState(entityID: link.entityID)
                guard !Task.isCancelled else { return }
                acquisitionStatus =
                    monitorState.latestAcquisition?.status
                    ?? monitorState.monitor?.acquisitionStatus
            } catch is CancellationError {
                return
            } catch {
                // The detail and its navigation thumbnail remain usable when this
                // best-effort acquisition status refresh is temporarily unavailable.
            }
        }
    #endif

    func handlePrunedEntity() {
        videoPlaybackSession?.inlinePlaybackWillNavigate()
        dependencies.onEntityMutated()
        dismiss()
    }

    func updateRating(_ value: Int?) async -> Bool {
        await performMutation(.rating(value))
    }

    func toggleFlag(_ action: EntityDetailActionID) async -> Bool {
        let mutation: EntityDetailMutation?
        switch action {
        case .favorite:
            mutation = state.favoriteToggleMutation
        case .organized:
            mutation = state.organizedToggleMutation
        default:
            mutation = nil
        }
        guard let mutation else { return false }
        return await performMutation(mutation)
    }

    func performMutation(_ mutation: EntityDetailMutation) async -> Bool {
        guard let request = state.beginMutation(canMutate: service.canMutate) else {
            return false
        }

        let saveOutcome = await service.save(mutation, id: link.entityID)
        guard state.finishMutationSave(saveOutcome, request: request) else {
            return false
        }

        let refreshOutcome = await service.load(id: link.entityID)
        state.finishMutationRefresh(refreshOutcome, request: request)
        return true
    }
}
