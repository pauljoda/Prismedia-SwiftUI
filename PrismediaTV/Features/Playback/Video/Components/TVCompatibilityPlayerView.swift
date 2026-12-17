#if os(tvOS)
    import SwiftUI

    struct TVPlayerView: View {
        let controller: VideoPlaybackController
        let compatibilityRequest: VideoCompatibilityPlaybackRequest?
        let title: String
        let trickplayPlaylistPath: String?
        let trickplayFrameLoader: (any TrickplayFrameLoading)?
        let onRequestDismiss: () -> Void

        @Environment(\.visualFilterService) private var visualFilterService
        @Environment(\.artworkPrimaryAccent) private var artworkPrimaryAccent
        @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @State private var controlsVisible = true
        @State private var controlsDismissGeneration = 0
        @State private var optionsFocusEnabled = false
        @State private var trickplayFrames: [TrickplayPlaylist.Frame] = []
        @State private var previewTime: Double?
        @State private var seekOriginTime: Double?
        @State private var scrubPanOrigin = 0.0
        @State private var isScrubbing = false
        @State private var scanSide: VideoPlayerGestureSide?
        @State private var scanRate = VideoPlaybackScanPolicy.rates[0]
        @State private var scanRunGeneration = 0
        @State private var scanCommitGeneration = 0
        @FocusState private var focusedControl: TVCompatibilityPlayerFocusTarget?

        var body: some View {
            HStack(spacing: 0) {
                playbackStage
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                if controller.visualFilter.isEditing {
                    VideoFilterPanel(controller: controller, session: controller.visualFilter)
                        .containerRelativeFrame(.horizontal) { width, _ in width * 0.43 }
                        .prismediaFocusSection()
                }
            }
            .background(Color.black)
            .prismediaFocusSection()
            .onPlayPauseCommand(perform: handlePlayPauseCommand)
            .onExitCommand(perform: handleExitCommand)
            .task(id: controller.visualFilterEntityID) {
                guard !controller.isVisualPreview else { return }
                await controller.visualFilter.load(visualFilterService, for: controller.visualFilterEntityID)
            }
            .onChange(of: controller.visualFilter.isEditing) { _, editing in
                if !editing { handlePlaybackOptionSelection() }
            }
            .onChange(of: controller.isPlaying) { wasPlaying, isPlaying in
                if isPlaying {
                    resetControlsDismissTimer()
                } else if wasPlaying {
                    revealControlsAfterPause()
                }
            }
            .onChange(of: ObjectIdentifier(controller), initial: true) {
                resetPlaybackChrome()
            }
            .onAppear {
                moveFocus(to: .timeline)
            }
            .onDisappear {
                cancelSeekPreview()
            }
            .task(id: ObjectIdentifier(controller)) {
                await runControlsAutoDismissLoop()
            }
            .task(id: scanRunGeneration) {
                await runScanPreview()
            }
            .task(id: scanCommitGeneration) {
                guard scanSide != nil else { return }
                try? await Task.sleep(for: scanSettleDelay)
                guard !Task.isCancelled, scanSide != nil else { return }
                finishScan(resumePlayback: true)
            }
            .task(id: trickplayPlaylistPath) {
                await loadTrickplayFrames()
            }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: controlsVisible)
        }

        private var playbackStage: some View {
            ZStack {
                Color.black
                TVPlayerRenderSurface(
                    controller: controller,
                    compatibilityRequest: compatibilityRequest
                )
                .ignoresSafeArea(edges: controller.visualFilter.isEditing ? [] : .all)
                .allowsHitTesting(false)
                VideoSubtitlePlaybackOverlay(
                    assContents: compatibilityRequest == nil ? controller.activeAssSubtitleContents : nil,
                    content: controller.activeSubtitleContent,
                    appearance: controller.subtitleAppearance,
                    player: controller.player,
                    additionalBottomInset: controlsVisible && !controller.visualFilter.isEditing ? 240 : 0
                )
                .allowsHitTesting(false)
                .ignoresSafeArea(edges: controller.visualFilter.isEditing ? [] : .all)

                if !controller.visualFilter.isEditing {
                    if controlsVisible {
                        chrome
                            .transition(.opacity)
                    } else {
                        hiddenPlaybackInteractionSurface
                    }
                }

                if controller.isWaiting {
                    ProgressView()
                        .controlSize(.large)
                        .tint(artworkPrimaryAccent)
                        .accessibilityLabel("Buffering")
                }

                if let scanSide {
                    TVPlaybackScanIndicator(side: scanSide, rate: scanRate)
                }
            }
        }

        private var chrome: some View {
            ZStack {
                LinearGradient(
                    colors: [.black.opacity(0.58), .clear, .black.opacity(0.82)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .allowsHitTesting(false)

                VStack(spacing: 0) {
                    header
                    Spacer()
                    bottomChrome
                }
                .padding(.horizontal, PrismediaLayout.televisionContentInset)
                .padding(.vertical, PrismediaSpacing.screen)
            }
        }

        private var header: some View {
            VStack(alignment: .leading, spacing: PrismediaSpacing.small) {
                Text(title)
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(PrismediaColor.onMedia)
                if !controller.badges.isEmpty {
                    Text(controller.badges.map(\.label).joined(separator: " · "))
                        .font(.caption.weight(.medium))
                        .foregroundStyle(PrismediaColor.onMedia.opacity(0.78))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }

        private var bottomChrome: some View {
            VStack(spacing: PrismediaSpacing.medium) {
                HStack(spacing: PrismediaSpacing.large) {
                    if let marker = controller.markers.last(where: {
                        $0.seconds <= displayedTime && ($0.endSeconds ?? .infinity) > displayedTime
                    }) {
                        Label(marker.title, systemImage: "bookmark")
                            .font(.headline)
                            .foregroundStyle(PrismediaColor.onMedia)
                    }
                    Spacer()
                    playbackOptionButtons
                }

                playbackTimeline

                HStack(spacing: PrismediaSpacing.medium) {
                    Text(VideoPlaybackPresentation.clockTime(displayedTime))
                        .font(.caption.monospacedDigit().weight(.semibold))
                        .foregroundStyle(PrismediaColor.onMedia.opacity(0.84))
                    Spacer()
                    Text("−\(VideoPlaybackPresentation.clockTime(max(0, controller.duration - displayedTime)))")
                        .font(.caption.monospacedDigit().weight(.semibold))
                        .foregroundStyle(PrismediaColor.onMedia.opacity(0.84))
                }
            }
        }

        private var playbackTimeline: some View {
            TVPlaybackScrubber(
                controlsVisible: controlsVisible,
                isFocusEnabled: !optionsFocusEnabled,
                isGrabbed: isScrubbing,
                isScrollingEnabled: isScrubbing,
                onFocusChange: handleTimelineFocusChange,
                onRevealControls: revealControls,
                onMoveToOptions: moveToPlaybackOptions,
                onPrimaryAction: handlePrimaryAction,
                onHorizontalPress: handleHorizontalPress,
                onPanBegan: beginPan,
                onPanChanged: updatePan,
                onPanEnded: endPan
            ) {
                TVVideoPlaybackTimeline(
                    currentTime: displayedTime,
                    duration: controller.duration,
                    originTime: seekOriginTime,
                    isFocused: focusedControl == .timeline,
                    isSeeking: isSeeking,
                    previewFrame: trickplayFrame,
                    markers: controller.markers
                )
            }
            .frame(height: 72)
            .focused($focusedControl, equals: .timeline)
            .focusEffectDisabled()
            .accessibilityLabel("Playback timeline")
            .accessibilityValue(timelineAccessibilityValue)
            .accessibilityIdentifier("video-player.compatibility-surface")
        }

        private var hiddenPlaybackInteractionSurface: some View {
            TVPlaybackScrubber(
                controlsVisible: false,
                isFocusEnabled: true,
                isGrabbed: false,
                isScrollingEnabled: false,
                onFocusChange: handleTimelineFocusChange,
                onRevealControls: revealControls,
                onMoveToOptions: moveToPlaybackOptions,
                onPrimaryAction: handlePrimaryAction,
                onHorizontalPress: handleHorizontalPress,
                onPanBegan: {},
                onPanChanged: { _ in },
                onPanEnded: {}
            ) {
                Color.clear
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .focused($focusedControl, equals: .timeline)
            .focusEffectDisabled()
            .accessibilityLabel("Playback timeline")
            .accessibilityValue(timelineAccessibilityValue)
            .accessibilityIdentifier("video-player.compatibility-surface")
        }

        private var playbackOptionButtons: some View {
            PrismediaGlassButtonGroup(spacing: PrismediaSpacing.large) {
                optionButton(.audio, target: .audio, systemImage: "waveform")
                optionButton(.subtitles, target: .subtitles, systemImage: "captions.bubble")
                optionButton(.speed, target: .speed, systemImage: "speedometer")
                if controller.visualFilter.available {
                    optionButton(.filters, target: .filters, systemImage: "camera.filters")
                }
                if !controller.markers.isEmpty {
                    optionButton(.markers, target: .markers, systemImage: "bookmark")
                }
            }
            .prismediaFocusSection()
        }

        private func optionButton(
            _ menu: TVPlaybackOptionsMenu,
            target: TVCompatibilityPlayerFocusTarget,
            systemImage: String
        ) -> some View {
            TVPlaybackOptionMenuButton(
                controller: controller,
                menu: menu,
                focusTarget: target,
                systemImage: systemImage,
                focusedControl: $focusedControl,
                onMove: { handlePlaybackOptionsMove(from: target, direction: $0) },
                onInteraction: handlePlaybackOptionSelection
            )
            .equatable()
        }

        private var displayedTime: Double {
            previewTime ?? controller.currentTime
        }

        private var trickplayFrame: TrickplayPlaylist.Frame? {
            TrickplayPlaylist(frames: trickplayFrames).frame(at: displayedTime)
        }

        private var timelineAccessibilityValue: String {
            let position = VideoPlaybackTimelineAccessibility.value(
                currentTime: displayedTime,
                duration: controller.duration
            )
            if isScrubbing { return "\(position), Scrubbing" }
            if let scanSide {
                let action = scanSide == .left ? "Rewinding" : "Fast forwarding"
                return "\(position), \(action) at \(Int(scanRate)) times"
            }
            return position
        }

        private var isSeeking: Bool {
            isScrubbing || scanSide != nil
        }

        private var canAutoDismissControls: Bool {
            VideoPlayerChromePolicy.shouldAutoHide(
                isPlaying: controller.isPlaying,
                optionsPresented: optionsFocusEnabled || voiceOverEnabled || controller.visualFilter.isEditing
            )
        }

        private var controlsAutoDismissDelay: Duration {
            #if DEBUG
                PrismediaUITestBootstrap.videoControlsAutoHideDelay()
                    ?? VideoPlayerChromePolicy.tvAutoHideDelay
            #else
                VideoPlayerChromePolicy.tvAutoHideDelay
            #endif
        }

        private var scanSettleDelay: Duration {
            #if DEBUG
                PrismediaUITestBootstrap.videoScanSettleDelay() ?? .milliseconds(900)
            #else
                .milliseconds(900)
            #endif
        }

        private func revealControls() {
            controlsVisible = true
            resetControlsDismissTimer()
        }

        private func resetControlsDismissTimer() {
            controlsDismissGeneration += 1
        }

        private func runControlsAutoDismissLoop() async {
            let clock = ContinuousClock()
            var observedGeneration = controlsDismissGeneration
            var countdownStart: ContinuousClock.Instant?

            while !Task.isCancelled {
                let shouldCountDown = controlsVisible && canAutoDismissControls
                if observedGeneration != controlsDismissGeneration {
                    observedGeneration = controlsDismissGeneration
                    countdownStart = shouldCountDown ? clock.now : nil
                } else if !shouldCountDown {
                    countdownStart = nil
                } else if let countdownStart {
                    if clock.now - countdownStart >= controlsAutoDismissDelay {
                        optionsFocusEnabled = false
                        controlsVisible = false
                    }
                } else {
                    countdownStart = clock.now
                }

                do {
                    try await Task.sleep(for: .milliseconds(100))
                } catch {
                    return
                }
            }
        }

        private func resetPlaybackChrome() {
            cancelSeekPreview()
            optionsFocusEnabled = false
            controlsVisible = true
            resetControlsDismissTimer()
            moveFocus(to: .timeline)
        }

        private func revealControlsAfterPause() {
            Task { @MainActor in
                await Task.yield()
                guard !controller.isPlaying, !controller.isWaiting else { return }
                revealControls()
            }
        }

        private func moveToPlaybackOptions() {
            revealControls()
            optionsFocusEnabled = true
            Task { @MainActor in
                await Task.yield()
                moveFocus(to: .audio)
            }
        }

        private func handlePlaybackOptionSelection() {
            optionsFocusEnabled = false
            revealControls()
            moveFocus(to: .timeline)
        }

        private func handlePlaybackOptionsMove(
            from source: TVCompatibilityPlayerFocusTarget,
            direction: MoveCommandDirection
        ) {
            let target: TVCompatibilityPlayerFocusTarget?
            switch (source, direction) {
            case (.audio, .right): target = .subtitles
            case (.subtitles, .left): target = .audio
            case (.subtitles, .right): target = .speed
            case (.speed, .left): target = .subtitles
            case (_, .down): target = .timeline
            case (.audio, .left): target = .audio
            case (.speed, .right):
                target = controller.visualFilter.available ? .filters : (controller.markers.isEmpty ? .speed : .markers)
            case (.filters, .left): target = .speed
            case (.filters, .right): target = controller.markers.isEmpty ? .filters : .markers
            case (.markers, .left): target = controller.visualFilter.available ? .filters : .speed
            case (.markers, .right): target = .markers
            default: target = nil
            }
            if target == .timeline {
                optionsFocusEnabled = false
                Task { @MainActor in
                    await Task.yield()
                    moveFocus(to: .timeline)
                }
            } else if let target {
                moveFocus(to: target)
            }
            revealControls()
        }

        private func handleTimelineFocusChange(_ isFocused: Bool) {
            Task { @MainActor in
                guard !optionsFocusEnabled else { return }
                if isFocused {
                    guard focusedControl != .timeline else { return }
                    focusedControl = .timeline
                } else if focusedControl == .timeline {
                    focusedControl = nil
                }
            }
        }

        private func handlePrimaryAction() {
            revealControls()
            moveFocus(to: .timeline)

            if scanSide != nil {
                finishScan(resumePlayback: true)
            } else if controller.isPlaying || controller.isWaiting {
                controller.pause()
            } else if isScrubbing {
                commitScrub(resumePlayback: true)
            } else {
                beginScrub()
            }
        }

        private func handlePlayPauseCommand() {
            if controller.visualFilter.isEditing {
                controller.togglePlayback()
                return
            }
            revealControls()
            moveFocus(to: .timeline)
            if scanSide != nil {
                finishScan(resumePlayback: true)
                return
            }
            if isScrubbing {
                commitScrub(resumePlayback: true)
                return
            }
            controller.togglePlayback()
        }

        private func handleExitCommand() {
            if controller.visualFilter.isEditing {
                controller.visualFilter.cancel()
                return
            }
            guard controlsVisible else {
                onRequestDismiss()
                return
            }
            hideControls()
        }

        private func handleHorizontalPress(_ side: VideoPlayerGestureSide) {
            if isScrubbing {
                previewTime = boundedTime(displayedTime + (side == .left ? -10 : 10))
                revealControls()
                return
            }

            if controller.isPlaying || controller.isWaiting {
                controller.skip(by: side == .left ? -10 : 10)
                if controlsVisible { resetControlsDismissTimer() }
                return
            }

            beginOrAdvanceScan(on: side)
        }

        private func beginOrAdvanceScan(on side: VideoPlayerGestureSide) {
            let rate = VideoPlaybackScanPolicy.nextRate(
                currentSide: scanSide,
                currentRate: scanRate,
                direction: side
            )
            if scanSide == nil {
                seekOriginTime = controller.currentTime
                previewTime = controller.currentTime
            }
            scanSide = side
            scanRate = rate
            scanRunGeneration += 1
            scanCommitGeneration += 1
            revealControls()
        }

        private func runScanPreview() async {
            guard let side = scanSide else { return }
            let rate = scanRate
            let direction = side == .left ? -1.0 : 1.0
            while !Task.isCancelled, scanSide == side, scanRate == rate {
                try? await Task.sleep(for: .milliseconds(50))
                guard !Task.isCancelled, scanSide == side, scanRate == rate else { return }
                previewTime = boundedTime(displayedTime + direction * Double(rate) * 0.05)
            }
        }

        private func finishScan(resumePlayback: Bool) {
            guard scanSide != nil, let target = previewTime else { return }
            clearSeekPreview()
            controller.seek(to: target) { finished in
                guard finished, resumePlayback else { return }
                controller.play()
            }
        }

        private func beginScrub() {
            guard controller.duration > 0 else { return }
            controller.pause()
            seekOriginTime = controller.currentTime
            previewTime = controller.currentTime
            scrubPanOrigin = controller.currentTime
            isScrubbing = true
            revealControls()
        }

        private func commitScrub(resumePlayback: Bool = false) {
            guard isScrubbing, let target = previewTime else { return }
            clearSeekPreview()
            controller.seek(to: target) { finished in
                guard finished, resumePlayback else { return }
                controller.play()
            }
        }

        private func beginPan() {
            guard isScrubbing else { return }
            scrubPanOrigin = displayedTime
            revealControls()
        }

        private func updatePan(_ translation: CGFloat) {
            guard isScrubbing, controller.duration > 0 else { return }
            previewTime = VideoPlaybackScrubPolicy.targetTime(
                origin: scrubPanOrigin,
                translation: Double(translation),
                duration: controller.duration
            )
            resetControlsDismissTimer()
        }

        private func endPan() {
            guard isScrubbing else { return }
            scrubPanOrigin = displayedTime
            revealControls()
        }

        private func cancelSeekPreview() {
            clearSeekPreview()
        }

        private func clearSeekPreview() {
            isScrubbing = false
            scanSide = nil
            scanRate = VideoPlaybackScanPolicy.rates[0]
            previewTime = nil
            seekOriginTime = nil
            scanRunGeneration += 1
            scanCommitGeneration += 1
        }

        private func hideControls() {
            cancelSeekPreview()
            optionsFocusEnabled = false
            controlsVisible = false
            moveFocus(to: .timeline)
        }

        private func boundedTime(_ time: Double) -> Double {
            max(0, min(time, controller.duration > 0 ? controller.duration : time))
        }

        private func loadTrickplayFrames() async {
            trickplayFrames = []
            guard let trickplayPlaylistPath, let trickplayFrameLoader else { return }
            let frames = await trickplayFrameLoader.loadFrames(
                playlistPath: trickplayPlaylistPath
            )
            guard !Task.isCancelled, self.trickplayPlaylistPath == trickplayPlaylistPath else {
                return
            }
            trickplayFrames = frames
        }

        private func moveFocus(to target: TVCompatibilityPlayerFocusTarget) {
            focusedControl = nil
            Task { @MainActor in
                await Task.yield()
                focusedControl = target
            }
        }
    }

    #if DEBUG
        #Preview("TV Player") {
            TVPlayerView(
                controller: VideoPlaybackController(
                    videoID: UUID(uuidString: "A57450E8-AC6C-4930-9C1E-B3995675D702")!,
                    service: VideoPlaybackPreviewService()
                ),
                compatibilityRequest: nil,
                title: "Signal in the Static",
                trickplayPlaylistPath: nil,
                trickplayFrameLoader: nil,
                onRequestDismiss: {}
            )
        }
    #endif
#endif
