import SwiftUI

extension EntityDetailView {
    var activePlaybackOwnerLink: EntityLink? {
        if let thumbnailPlaybackLink { return thumbnailPlaybackLink }
        if suppressesRoutePlayback { return nil }
        return link
    }

    func ratingDidChange(_ value: Int?) {
        Task {
            if await updateRating(value) {
                dependencies.onEntityMutated()
            }
        }
    }

    func visibleChildGroups(in detail: EntityDetail) -> [EntityGroup] {
        switch detail.kind {
        case .book:
            // Do not repeat playable parts as a grid of links back to the same book.
            let parts = Set(mappedBookChapters.compactMap { $0.audioTrack?.id })
            let paired = detail.bookFormat == .epub && AudiobookPlaybackProjection(detail: detail) != nil
            return detail.childrenByKind.filter { group in
                guard group.kind == .audioTrack else { return true }
                return !paired && !group.entities.allSatisfy { parts.contains($0.id) }
            }
        case .movie:
            return detail.childrenByKind.filter { $0.kind != .video }
        default:
            return detail.childrenByKind
        }
    }

    @ViewBuilder
    func childGroupsView(for detail: EntityDetail) -> some View {
        if GalleryChildGroupsPresentation.isAvailable(for: detail.kind) {
            GalleryDetailChildGroupsView(
                galleryID: detail.id,
                groups: detail.childrenByKind,
                horizontalPadding: detailHorizontalPadding,
                dependencies: dependencies
            )
        } else if detail.kind == .videoSeason || detail.kind == .videoSeries {
            EntityDetailChildGroupsView(
                groups: visibleChildGroups(in: detail),
                horizontalPadding: detailHorizontalPadding,
                onPrimaryAction: { item in
                    if item.kind == .videoEpisode, item.hasSourceMedia {
                        beginThumbnailPlayback(item)
                    } else {
                        #if os(iOS)
                            router.open(link: EntityLink(thumbnail: item))
                        #else
                            advancedEntityLink = EntityLink(thumbnail: item)
                        #endif
                    }
                }
            )
        } else {
            EntityDetailChildGroupsView(
                groups: visibleChildGroups(in: detail),
                horizontalPadding: detailHorizontalPadding
            )
        }
    }

    @ViewBuilder
    func mainSupplementView(for detail: EntityDetail) -> some View {
        if let referencePresentation = EntityDetailReferencedContentPresentation(detail: detail),
            let entityGridLoader = dependencies.entityGridLoader
        {
            EntityDetailReferencedContentView(
                presentation: referencePresentation,
                loader: entityGridLoader
            )
            .padding(.horizontal, detailHorizontalPadding)
        }

        #if !os(tvOS)
            if detail.kind == .gallery || detail.kind == .videoSeries || detail.kind == .videoSeason {
                VisualFilterAction(
                    id: detail.id, title: detail.title,
                    scope: detail.kind == .gallery ? "gallery" : (detail.kind == .videoSeason ? "season" : "series"),
                    video: detail.kind == .gallery ? nil : dependencies.videoPlaybackService,
                    images: detail.kind == .gallery ? dependencies.imageSourceLoader : nil
                )
                .padding(.horizontal, detailHorizontalPadding)
            }
        #endif

        if detail.kind == .collection {
            CollectionMembersView(
                collectionID: detail.id,
                phase: collectionMembersState.phase,
                horizontalPadding: detailHorizontalPadding,
                retry: {
                    Task { await reloadCollectionMembers() }
                }
            )
        } else if detail.kind == .gallery || !visibleChildGroups(in: detail).isEmpty {
            childGroupsView(for: detail)
        }
    }

    func beginThumbnailPlayback(_ thumbnail: EntityThumbnail) {
        beginPlayback(
            EntityLink(thumbnail: thumbnail, intent: .playback),
            startAt: thumbnail.isFinished ? 0 : thumbnail.resumeSeconds
        )
    }

    func beginPlayback(
        _ playbackLink: EntityLink,
        startAt startSeconds: Double? = nil,
        pendingActionID: EntityDetailActionID? = nil
    ) {
        suppressesRoutePlayback = false
        #if os(iOS)
            isVideoFullscreenLaunchActive = true
        #endif
        #if !os(tvOS)
            pendingVideoPlaybackActionID = pendingActionID
        #endif
        videoPlaybackStartOverrideSeconds = startSeconds
        thumbnailPlaybackLink = playbackLink
    }

    func beginDetailVideoPlayback(
        startAt startSeconds: Double? = nil,
        pendingActionID: EntityDetailActionID
    ) {
        beginPlayback(
            EntityLink(
                entityID: link.entityID,
                kind: link.kind,
                parentEntityID: link.parentEntityID,
                parentKind: link.parentKind,
                intent: .playback,
                sourceThumbnail: link.sourceThumbnail,
                thumbnailPreview: link.thumbnailPreview,
                mediaSequence: link.mediaSequence
            ),
            startAt: startSeconds,
            pendingActionID: pendingActionID
        )
    }

    func hasPlayableVideo(_ detail: EntityDetail) -> Bool {
        PlayableVideoResolver.videoID(
            in: detail,
            sourceThumbnail: link.sourceThumbnail
        ) != nil
    }

    func videoPrimaryActions(for detail: EntityDetail) -> [EntityDetailAction] {
        guard hasPlayableVideo(detail) else { return [] }
        let resumeSeconds = videoResumeSeconds(for: detail)
        guard resumeSeconds > 0 else {
            return [
                EntityDetailAction(
                    id: .play,
                    title: (detail.kind == .videoEpisode || detail.kind.isStandaloneVideo)
                        && (resolvedVideoTechnicalDetail ?? detail).capability(EntityConsumptionCapability.self)?.completedAt != nil
                        ? "Play Again" : "Play",
                    systemImage: "play.fill",
                    isSelected: false,
                    isPrimary: true
                )
            ]
        }
        return [
            EntityDetailAction(
                id: .resume,
                title: "Resume \(VideoPlaybackPresentation.clockTime(resumeSeconds))",
                systemImage: "play.fill",
                isSelected: false,
                isPrimary: true
            ),
            EntityDetailAction(
                id: .play,
                title: "Start Over",
                systemImage: "arrow.counterclockwise",
                isSelected: false,
                isPrimary: true
            ),
        ]
    }

    func videoResumeSeconds(for detail: EntityDetail) -> Double {
        if let live = liveVideoResumeSeconds { return live.isFinite ? max(0, live) : 0 }
        let source = PlayableVideoResolver.movieSource(in: detail, sourceThumbnail: link.sourceThumbnail)
        let media = source == nil ? detail : resolvedVideoTechnicalDetail
        if let saved = media?.capability(EntityConsumptionCapability.self) { return saved.resumableSeconds }
        guard detail.kind.isStandaloneVideo, let thumbnail = source ?? link.sourceThumbnail,
            thumbnail.id == (source?.id ?? detail.id), !thumbnail.isFinished,
            let seconds = thumbnail.resumeSeconds, seconds.isFinite
        else { return 0 }
        return max(0, seconds)
    }

    func loadResolvedVideoTechnicalDetail(for detail: EntityDetail) async {
        resolvedVideoTechnicalDetail = nil
        guard let videoID = PlayableVideoResolver.videoID(
            in: detail,
            sourceThumbnail: link.sourceThumbnail
        ), videoID != detail.id else { return }

        do {
            let resolved = try await dependencies.detailLoader.loadEntity(id: videoID)
            guard !Task.isCancelled, currentDetail?.id == detail.id else { return }
            resolvedVideoTechnicalDetail = resolved
        } catch {
            // Thumbnail media facts remain available when the technical detail cannot load.
        }
    }
}
