import SwiftUI

struct VideoEntityPlaybackView: View {
    let detail: EntityDetail
    let ownerLink: EntityLink
    let detailLoader: any EntityDetailLoading
    let playbackService: any VideoPlaybackServicing
    let trickplayFrameLoader: (any TrickplayFrameLoading)?
    let preparation: VideoPlaybackPreparationCoordinator
    let presentationMode: VideoPlaybackPresentationMode
    let tvLayout: TVVideoPlaybackLayout
    let presentsFullscreenOnTV: Bool
    let fullscreenPlaybackStartOverrideSeconds: Double?
    let onFullscreenDismiss: () -> Void
    let onPlaybackPositionChanged: (VideoPlaybackProgressSnapshot) -> Void
    let onPlaybackProgressCommitted: (VideoPlaybackProgressSnapshot) -> Void
    let onAdvance: (EntityLink) -> Void

    init(
        detail: EntityDetail,
        ownerLink: EntityLink,
        detailLoader: any EntityDetailLoading,
        playbackService: any VideoPlaybackServicing,
        trickplayFrameLoader: (any TrickplayFrameLoading)? = nil,
        preparation: VideoPlaybackPreparationCoordinator,
        presentationMode: VideoPlaybackPresentationMode = .inline,
        tvLayout: TVVideoPlaybackLayout = .standard,
        presentsFullscreenOnTV: Bool = false,
        fullscreenPlaybackStartOverrideSeconds: Double? = nil,
        onFullscreenDismiss: @escaping () -> Void = {},
        onPlaybackPositionChanged: @escaping (VideoPlaybackProgressSnapshot) -> Void = { _ in },
        onPlaybackProgressCommitted: @escaping (VideoPlaybackProgressSnapshot) -> Void = { _ in },
        onAdvance: @escaping (EntityLink) -> Void
    ) {
        self.detail = detail
        self.ownerLink = ownerLink
        self.detailLoader = detailLoader
        self.playbackService = playbackService
        self.trickplayFrameLoader = trickplayFrameLoader
        self.preparation = preparation
        self.presentationMode = presentationMode
        self.tvLayout = tvLayout
        self.presentsFullscreenOnTV = presentsFullscreenOnTV
        self.fullscreenPlaybackStartOverrideSeconds = fullscreenPlaybackStartOverrideSeconds
        self.onFullscreenDismiss = onFullscreenDismiss
        self.onPlaybackPositionChanged = onPlaybackPositionChanged
        self.onPlaybackProgressCommitted = onPlaybackProgressCommitted
        self.onAdvance = onAdvance
    }

    @Environment(\.videoPlaybackSession) private var playbackSession
    @State private var videoDetail: EntityDetail?
    @State private var playbackController: VideoPlaybackController?
    @State private var loadFailed = false
    #if os(tvOS)
        @State private var tvFullscreenPresentation: TVFullscreenPlaybackPresentation?
        @State private var automaticVideoLaunchID: UUID?
        @FocusState private var focusedLaunchIndex: Int?
    #endif
    @State private var isAdvancingPlayback = false
    @State private var isFullscreenPresented = false
    @State private var advanceNavigation = VideoPlaybackAdvanceNavigation()

    var body: some View {
        #if os(tvOS)
            tvBody
        #else
            Group {
                if presentationMode == .fullscreenOnly {
                    // The anchor that owns the fullscreen modal must outlive every
                    // preparation-phase change. Hanging it off the resolved player
                    // ties the presentation to `phase == .ready`, and any flicker
                    // of that state while the modal is mid-transition reads as the
                    // viewer closing the player.
                    Color.clear
                        .frame(width: 1, height: 1)
                        .accessibilityHidden(true)
                        .modifier(
                            VideoFullscreenPresentationModifier(
                                isPresented: $isFullscreenPresented,
                                controller: presentedPlaybackController,
                                title: presentedVideoDetail?.title ?? playbackTitle,
                                isInteractive: fullscreenPlayerIsInteractive,
                                preparationPhase: preparation.phase,
                                playRequested: preparation.playRequested,
                                resumeSeconds: preparation.requestedResumeSeconds,
                                trickplayPlaylistPath: trickplayPlaylistPath,
                                trickplayFrameLoader: trickplayFrameLoader,
                                onResume: { startPlayback() },
                                onRestart: { startPlayback(at: 0) },
                                onDismiss: { fullscreenPresentationDidChange(false) },
                                preparationCoordinator: preparation
                            )
                        )
                } else if preparation.phase == .ready,
                    let videoDetail = presentedVideoDetail,
                    let playbackController = presentedPlaybackController
                {
                    ResolvedVideoPlaybackView(
                        detail: videoDetail,
                        controller: playbackController,
                        presentationMode: presentationMode,
                        trickplayPlaylistPath: trickplayPlaylistPath,
                        trickplayFrameLoader: trickplayFrameLoader,
                        onFullscreenChange: fullscreenPresentationDidChange,
                        isFullScreen: $isFullscreenPresented
                    )
                } else {
                    VideoPlaybackPosterView(
                        detail: detail,
                        ownerLink: ownerLink,
                        phase: preparation.phase,
                        onPlay: startPlayback
                    )
                }
            }
            .frame(maxWidth: .infinity)
            .task(id: detail.id) {
                preparation.restoreActivePlaybackIfNeeded(
                    session: playbackSession,
                    ownerLink: ownerLink,
                    onPlaybackCompleted: playbackDidComplete
                )
                if presentationMode == .fullscreenOnly {
                    isFullscreenPresented = true
                    preparation.isFullscreenPresented = true
                    playbackSession?.isFullscreenPresented = true
                    // UIKit reattaches the presenting view during dismissal. Repeating the
                    // launch seek here would overwrite the final position with the opening bookmark.
                    guard !preparation.playRequested else { return }
                }
                #if DEBUG
                    if PrismediaUITestBootstrap.startsVideoAutomatically() {
                        startPlayback(at: fullscreenPlaybackStartOverrideSeconds)
                    } else if VideoPlaybackLaunchPolicy.shouldPrepareAutomatically(
                        for: ownerLink.intent
                    ) {
                        startPlayback(at: fullscreenPlaybackStartOverrideSeconds)
                    }
                #else
                    if VideoPlaybackLaunchPolicy.shouldPrepareAutomatically(for: ownerLink.intent) {
                        startPlayback(at: fullscreenPlaybackStartOverrideSeconds)
                    }
                #endif
            }
            .onChange(of: preparation.phase, initial: true) {
                if preparation.phase == .idle {
                    videoDetail = nil
                    playbackController = nil
                }
            }
            .alert("Couldn’t Play Video", isPresented: fullscreenPreparationErrorPresented) {
                Button("Try Again") { warmPlayback() }
                Button("Cancel", role: .cancel) { cancelFullscreenPreparation() }
            } message: {
                Text(fullscreenPreparationErrorMessage ?? "Please try again.")
            }
        #endif
    }

    #if os(tvOS)
        private var tvBody: some View {
            Group {
                if let videoDetail {
                    let options = TVPlaybackOptions(resumeSeconds: initialResumeSeconds(in: videoDetail))
                    HStack(spacing: PrismediaSpacing.section) {
                        ForEach(Array(options.actions.enumerated()), id: \.offset) { index, action in
                            TVPlaybackLaunchButton(
                                title: label(for: action, resumeSeconds: options.resumeSeconds),
                                systemImage: systemImage(for: action),
                                isPrimary: action == options.actions.first
                            ) {
                                startTVPlayback(videoDetail, action: action)
                            }
                            .focused($focusedLaunchIndex, equals: index)
                            .accessibilityIdentifier(identifier(for: action))
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, tvLayout == .compact ? 0 : PrismediaLayout.televisionContentInset)
                    .padding(.vertical, tvLayout == .compact ? PrismediaSpacing.small : PrismediaSpacing.large)
                    .prismediaFocusSection()
                    .defaultFocus($focusedLaunchIndex, detail.kind.isStandaloneVideo ? 0 : nil)
                    .task(id: videoDetail.id) {
                        // The actions resolve after the section tabs can already take focus.
                        guard detail.kind.isStandaloneVideo, !presentsFullscreenOnTV else { return }
                        await Task.yield()
                        guard !Task.isCancelled else { return }
                        focusedLaunchIndex = 0
                    }
                } else if loadFailed {
                    ContentUnavailableView("Video Unavailable", systemImage: "exclamationmark.triangle")
                } else {
                    ProgressView("Preparing playback options…")
                }
            }
            .task(id: detail.id) {
                await resolveVideo()
                guard !Task.isCancelled, presentsFullscreenOnTV, let videoDetail else { return }
                // Dismissing a full-screen cover can make the same hero appear again.
                if detail.kind.isStandaloneVideo {
                    guard automaticVideoLaunchID != detail.id else { return }
                    automaticVideoLaunchID = detail.id
                }
                let action = TVPlaybackOptions(
                    resumeSeconds: initialResumeSeconds(in: videoDetail)
                ).automaticAction
                startTVPlayback(videoDetail, action: action)
            }
            .fullScreenCover(
                item: $tvFullscreenPresentation,
                onDismiss: finishTVFullscreenPlayback
            ) { presentation in
                let controller = presentation.controller
                TVFullscreenPlayerSurface(
                    controller: controller,
                    title: videoDetail?.title ?? detail.title,
                    trickplayPlaylistPath: trickplayPlaylistPath,
                    trickplayFrameLoader: trickplayFrameLoader,
                    onRequestDismiss: { tvFullscreenPresentation = nil }
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .ignoresSafeArea()
            }
        }

        private func startTVPlayback(_ resolved: EntityDetail, action: TVPlaybackAction) {
            // Choosing Play or Resume is the playback request. Begin playback once
            // the item is loaded instead of requiring a second remote Play press.
            #if DEBUG
                let pausesForValidation = PrismediaUITestBootstrap.pausesVideoPlayback()
                let resumeAt = PrismediaUITestBootstrap.videoResumeSeconds() ?? action.startSeconds
            #else
                let pausesForValidation = false
                let resumeAt = action.startSeconds
            #endif
            let autoPlay = VideoPlaybackLaunchPolicy.shouldAutoPlayOnTV(
                isValidationPlaybackPaused: pausesForValidation
            )
            prepareController(
                for: resolved,
                resumeAt: resumeAt,
                autoPlay: autoPlay
            )
            guard let playbackController else { return }
            isFullscreenPresented = true
            tvFullscreenPresentation = TVFullscreenPlaybackPresentation(
                controller: playbackController
            )
        }

        private func stopTVPlayback() -> VideoPlaybackController? {
            let controller = playbackController
            if playbackSession?.activeController === controller {
                playbackSession?.reset()
            } else {
                controller?.stop()
            }
            playbackController = nil
            return controller
        }

        private func finishTVFullscreenPlayback() {
            isFullscreenPresented = false
            let controller = stopTVPlayback()
            let progress = controller.map { playbackProgressSnapshot(for: $0) }
            if let progress {
                onPlaybackPositionChanged(progress)
            }
            _ = advanceNavigation.fullscreenDidDismiss()
            onFullscreenDismiss()
            Task {
                await controller?.waitForPendingPlaybackReports()
                guard !Task.isCancelled, let progress else { return }
                onPlaybackProgressCommitted(progress)
                await refreshResolvedVideo()
            }
        }

        private func label(for action: TVPlaybackAction, resumeSeconds: Double) -> String {
            switch action {
            case .resume: "Resume \(playbackTimestamp(resumeSeconds))"
            case .play: (detail.kind == .videoEpisode || detail.kind.isStandaloneVideo)
                && videoDetail?.capability(EntityConsumptionCapability.self)?.completedAt != nil
                ? "Play Again" : "Play"
            case .playFromBeginning: "Start Over"
            }
        }

        private func playbackTimestamp(_ seconds: Double) -> String {
            let total = max(0, Int(seconds.rounded(.down)))
            let hours = total / 3_600
            let minutes = (total % 3_600) / 60
            let remainingSeconds = total % 60

            if hours > 0 {
                return String(format: "%d:%02d:%02d", hours, minutes, remainingSeconds)
            }
            return String(format: "%d:%02d", minutes, remainingSeconds)
        }

        private func systemImage(for action: TVPlaybackAction) -> String {
            switch action {
            case .resume: "play.fill"
            case .play: "play.fill"
            case .playFromBeginning: "arrow.counterclockwise"
            }
        }

        private func identifier(for action: TVPlaybackAction) -> String {
            switch action {
            case .resume: "video-detail.resume"
            case .play: "video-detail.play"
            case .playFromBeginning: "video-detail.play-from-beginning"
            }
        }
    #endif

    #if os(tvOS)
        private func resolveVideo() async {
            do {
                videoDetail = try await VideoEntityPlaybackStartup.resolve(
                    detail: detail,
                    sourceThumbnail: ownerLink.sourceThumbnail,
                    detailLoader: detailLoader
                )
            } catch is CancellationError {
                return
            } catch {
                loadFailed = true
            }
        }

        private func refreshResolvedVideo() async {
            guard let presentedVideoDetail else { return }
            do {
                let refreshed = try await detailLoader.loadEntity(id: presentedVideoDetail.id)
                guard !Task.isCancelled else { return }
                videoDetail = refreshed
                loadFailed = false
            } catch is CancellationError {
                return
            } catch {
                // Keep the last playable detail. The visible-page refresh will retry.
            }
        }
    #endif

    #if !os(tvOS)
        private func startPlayback(at startSeconds: Double? = nil) {
            warmPlayback()
            preparation.requestPlayback(from: startSeconds)
            #if DEBUG
                if PrismediaUITestBootstrap.pausesVideoPlayback() {
                    Task {
                        await preparation.waitUntilSettled()
                        preparation.controller?.pause()
                    }
                }
            #endif
        }

        private func warmPlayback() {
            preparation.start(
                VideoPlaybackPreparationRequest(
                    detail: detail,
                    ownerLink: ownerLink,
                    detailLoader: detailLoader,
                    playbackService: playbackService,
                    session: playbackSession,
                    onPlaybackCompleted: playbackDidComplete
                ))
        }

        private var playbackTitle: String {
            ownerLink.thumbnailPreview?.title ?? detail.title
        }

        private var fullscreenPlayerIsInteractive: Bool {
            guard let controller = presentedPlaybackController else { return false }
            return controller.isReadyToPlay
        }

        private func cancelFullscreenPreparation() {
            preparation.reset()
            if presentationMode == .fullscreenOnly {
                isFullscreenPresented = false
                onFullscreenDismiss()
            }
        }

        private var presentedVideoDetail: EntityDetail? {
            videoDetail ?? preparation.videoDetail
        }

        private var presentedPlaybackController: VideoPlaybackController? {
            playbackController ?? preparation.controller
        }
    #endif

    #if os(tvOS)
        private var presentedVideoDetail: EntityDetail? { videoDetail }
        private var presentedPlaybackController: VideoPlaybackController? { playbackController }
    #endif

    private func playbackDidComplete(_ resolvedID: UUID) {
        let lifecycle = preparation.lifecycleToken()
        Task {
            let outcome = await advancePlayback(after: resolvedID, lifecycle: lifecycle)
            #if os(tvOS)
                guard outcome == .exhausted,
                    preparation.isCurrent(lifecycle),
                    presentedVideoDetail?.id == resolvedID,
                    isFullscreenPresented
                else { return }
                tvFullscreenPresentation = nil
            #endif
        }
    }

    private func prepareController(
        for resolved: EntityDetail,
        resumeAt: Double,
        autoPlay: Bool = false,
        restoreLink: EntityLink? = nil,
        activationOwnerLink: EntityLink? = nil
    ) {
        let controller: VideoPlaybackController
        if let playbackSession {
            controller = playbackSession.activate(
                ownerLink: activationOwnerLink ?? ownerLink,
                restoreLink: restoreLink,
                videoDetail: resolved,
                nowPlayingDetail: activationOwnerLink == nil ? detail : nil,
                resumeAt: resumeAt,
                autoPlay: autoPlay
            )
        } else {
            let subtitles =
                resolved.capabilities.compactMap { capability -> [EntitySubtitle]? in
                    guard case .subtitles(let subtitles) = capability else { return nil }
                    return subtitles.items
                }.first ?? []
            controller = VideoPlaybackController(
                videoID: resolved.id,
                service: playbackService,
                sidecarSubtitles: subtitles
            )
            controller.setVisualFilterOwner(activationOwnerLink ?? ownerLink, source: activationOwnerLink == nil ? detail : nil)
            controller.loadMarkers(from: resolved)
            Task {
                await controller.load(resumeAt: resumeAt)
                guard !Task.isCancelled, autoPlay else { return }
                controller.play()
            }
        }
        controller.onPlaybackCompleted = { [resolvedID = resolved.id] in
            playbackDidComplete(resolvedID)
        }
        adoptPlaybackController(controller)
    }

    private func advancePlayback(
        after completedVideoID: UUID,
        lifecycle: VideoPlaybackLifecycleToken
    ) async -> VideoPlaybackAdvanceOutcome {
        guard !isAdvancingPlayback,
            preparation.isCurrent(lifecycle),
            let completedDetail = presentedVideoDetail,
            completedDetail.id == completedVideoID
        else { return .ignored }

        isAdvancingPlayback = true
        defer { isAdvancingPlayback = false }

        let resolver = VideoPlaybackAdvanceResolver(loader: detailLoader)
        guard
            let resolution = await resolver.resolveNext(
                after: completedDetail,
                lifecycleIsCurrent: { preparation.isCurrent(lifecycle) }
            )
        else {
            return preparation.isCurrent(lifecycle) && !Task.isCancelled
                ? .exhausted
                : .ignored
        }
        guard preparation.isCurrent(lifecycle) else { return .ignored }

        videoDetail = resolution.detail
        let playbackOwnerLink = advancedPlaybackOwnerLink(for: resolution.link)
        advanceController(to: resolution.detail, link: playbackOwnerLink)
        if let destination = advanceNavigation.receive(
            resolution.link,
            isFullscreen: isFullscreenPresented
        ) {
            onAdvance(destination)
        }
        return .advanced
    }

    private func advancedPlaybackOwnerLink(for successorLink: EntityLink) -> EntityLink {
        guard ownerLink.kind == .videoSeason,
            let successor = successorLink.sourceThumbnail
        else { return successorLink }
        return EntityLink(thumbnail: successor, intent: .playback)
    }

    private func fullscreenPresentationDidChange(_ isPresented: Bool) {
        // `isFullscreenPresented` is the binding that drove this change already.
        preparation.isFullscreenPresented = isPresented
        playbackSession?.isFullscreenPresented = isPresented
        guard !isPresented else { return }
        let advancedWhileFullscreen = advanceNavigation.fullscreenDidDismiss()
        guard presentationMode == .fullscreenOnly || advancedWhileFullscreen else { return }
        let controller = presentedPlaybackController
        let progress = controller.map { playbackProgressSnapshot(for: $0) }
        if let progress {
            onPlaybackPositionChanged(progress)
        }
        controller?.stop()
        playbackSession?.reset()
        preparation.reset()
        videoDetail = nil
        playbackController = nil
        onFullscreenDismiss()
        Task {
            await controller?.waitForPendingPlaybackReports()
            guard !Task.isCancelled, let progress else { return }
            onPlaybackProgressCommitted(progress)
        }
    }

    #if !os(tvOS)
        private var fullscreenPreparationErrorMessage: String? {
            guard presentationMode == .fullscreenOnly,
                case .failure(let message) = preparation.phase
            else { return nil }
            return message
        }

        private var fullscreenPreparationErrorPresented: Binding<Bool> {
            Binding(
                get: { fullscreenPreparationErrorMessage != nil },
                set: { _ in }
            )
        }
    #endif

    private func advanceController(to detail: EntityDetail, link: EntityLink) {
        if let currentController = presentedPlaybackController,
            let controller = playbackSession?.advance(
                from: currentController,
                to: link,
                videoDetail: detail
            )
        {
            controller.onPlaybackCompleted = { [resolvedID = detail.id] in
                playbackDidComplete(resolvedID)
            }
            adoptPlaybackController(controller)
            return
        }

        prepareController(
            for: detail,
            resumeAt: 0,
            autoPlay: true,
            restoreLink: link,
            activationOwnerLink: link
        )
    }

    private func consumption(in detail: EntityDetail) -> EntityConsumptionCapability? {
        detail.capabilities.compactMap { capability -> EntityConsumptionCapability? in
            guard case .consumption(let playback) = capability else { return nil }
            return playback
        }.first
    }

    private func adoptPlaybackController(_ controller: VideoPlaybackController) {
        playbackController = controller
        if let advancedDetail = videoDetail {
            preparation.adopt(controller: controller, videoDetail: advancedDetail)
        }
        #if os(tvOS)
            tvFullscreenPresentation?.updateController(controller)
        #endif
    }

    private func initialResumeSeconds(in detail: EntityDetail) -> Double {
        let consumption = consumption(in: detail)
        return VideoInitialResumePosition.resolve(
            detailResumeSeconds: consumption?.resumeSeconds,
            detailCompletedAt: consumption?.completedAt,
            thumbnailResumeSeconds: ownerLink.thumbnailPreview?.resumeSeconds
        )
    }

    private var trickplayPlaylistPath: String? {
        if let path = ownerLink.sourceThumbnail?.trickplayPlaylistPath {
            return path
        }
        return presentedVideoDetail?.capabilities.compactMap { capability -> String? in
            guard case .files(let files) = capability else { return nil }
            return files.items.first(where: { $0.role == "trickplay" })?.path
        }.first
    }

    private func playbackProgressSnapshot(
        for controller: VideoPlaybackController
    ) -> VideoPlaybackProgressSnapshot {
        VideoPlaybackProgressSnapshot(
            videoID: presentedVideoDetail?.id ?? detail.id,
            positionSeconds: controller.currentTime,
            durationSeconds: controller.duration
        )
    }
}

#if !os(tvOS)
    #if DEBUG
        #Preview("Video Player · Native") {
            @Previewable @State var preparation = VideoPlaybackPreparationCoordinator()
            let json = """
                {"id":"11111111-1111-1111-1111-111111111111","kind":"video","title":"Signal in the Static","hasSourceMedia":true,"capabilities":[],"childrenByKind":[],"relationships":[]}
                """
            let detail = try! PrismediaJSON.decoder().decode(EntityDetail.self, from: Data(json.utf8))
            PreviewShell {
                VideoEntityPlaybackView(
                    detail: detail,
                    ownerLink: EntityLink(entityID: detail.id, kind: detail.kind),
                    detailLoader: VideoPlaybackPreviewLoader(detail: detail),
                    playbackService: VideoPlaybackPreviewService(),
                    preparation: preparation,
                    onAdvance: { _ in }
                )
                .background(Color.black)
            }
        }

        #if !os(tvOS)
            #Preview("Video Player · Deferred States") {
                let json = """
                    {"id":"11111111-1111-1111-1111-111111111111","kind":"video","title":"Signal in the Static","hasSourceMedia":true,"capabilities":[],"childrenByKind":[],"relationships":[]}
                    """
                let detail = try! PrismediaJSON.decoder().decode(EntityDetail.self, from: Data(json.utf8))
                let owner = EntityLink(entityID: detail.id, kind: detail.kind)
                PreviewShell {
                    ScrollView {
                        VStack(spacing: PrismediaSpacing.extraLarge) {
                            VideoPlaybackPosterView(
                                detail: detail,
                                ownerLink: owner,
                                phase: .idle,
                                onPlay: { _ in }
                            )
                            VideoPlaybackPosterView(
                                detail: detail,
                                ownerLink: owner,
                                phase: .loading,
                                onPlay: { _ in }
                            )
                            VideoPlaybackPosterView(
                                detail: detail,
                                ownerLink: owner,
                                phase: .failure("The server could not prepare this video."),
                                onPlay: { _ in }
                            )
                        }
                        .padding()
                    }
                    .background(PrismediaBackdrop())
                }
            }
        #endif
    #endif
#endif
