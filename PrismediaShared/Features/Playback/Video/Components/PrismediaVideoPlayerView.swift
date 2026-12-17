import AVFoundation
import SwiftUI

#if !os(tvOS)
    struct PrismediaVideoPlayerView: View {
        let controller: VideoPlaybackController
        let title: String
        let isInteractive: Bool
        let isExpanded: Bool
        var badges: [VideoPlaybackBadge] = []
        var trickplayPlaylistPath: String?
        var trickplayFrameLoader: (any TrickplayFrameLoading)?
        let onFullscreen: () -> Void
        var onDismiss: (() -> Void)?

        @Environment(\.visualFilterService) private var visualFilterService
        @Environment(\.horizontalSizeClass) private var horizontalSizeClass
        @Environment(\.verticalSizeClass) private var verticalSizeClass
        @Environment(\.artworkPrimaryAccent) private var artworkPrimaryAccent
        @State private var controlsVisible = true
        @State private var isScrubbing = false
        @State private var tabletopFold: CGRect?
        @State private var bookFold: CGRect?
        @State private var rotation = VideoPictureRotation()
        @State private var chromeActivityGeneration = 0
        @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        #if os(macOS)
            @FocusState private var hasKeyboardFocus: Bool
        #endif

        private var showsExpandedChrome: Bool { isExpanded || verticalSizeClass == .compact }

        var body: some View {
            playerLayout
                .contentShape(Rectangle())
                .onTabletopFoldChange { tabletopFold = $0 }
                .onBookFoldChange { bookFold = $0 }
                .onChange(of: ObjectIdentifier(controller)) {
                    rotation = VideoPictureRotation()
                    showControls()
                }
                #if os(iOS)
                    .simultaneousGesture(fullscreenDismissGesture)
                #endif
                .task(id: controller.visualFilterEntityID) {
                    guard !controller.isVisualPreview else { return }
                    await controller.visualFilter.load(visualFilterService, for: controller.visualFilterEntityID)
                }
                .onChange(of: controller.visualFilter.isEditing) { _, editing in
                    if editing && !isExpanded { onFullscreen() }
                    showControls()
                }
                .task(id: autoHideTaskIdentity) { await scheduleAutoHide() }
                .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: controlsVisible)
                .accessibilityIdentifier("video-player.surface")
                #if os(macOS)
                    .focusable(interactions: .edit)
                    .focused($hasKeyboardFocus)
                    .onAppear { hasKeyboardFocus = true }
                    .onContinuousHover { phase in
                        guard case .active = phase else { return }
                        pointerMovedOverPlayer()
                    }
                    .onKeyPress(.space, action: togglePlaybackFromKeyboard)
                    .onKeyPress(.leftArrow) { skipFromKeyboard(by: -10) }
                    .onKeyPress(.rightArrow) { skipFromKeyboard(by: 10) }
                    .onKeyPress(.escape, action: dismissFromKeyboard)
                #endif
        }

        /// The player stays attached across layout changes. Its bounds follow the
        /// media pane, while Playback and Picture share the other side of a fold.
        private var playerLayout: some View {
            dockLayout
                .overlayPreferenceValue(VideoStageBounds.self) { anchor in
                    GeometryReader { proxy in
                        let frame = anchor.map { proxy[$0] } ?? CGRect(origin: .zero, size: proxy.size)
                        videoStage(
                            rotation: usesTabletop ? VideoPictureRotation() : rotation,
                            subtitleBottomInset: isExpanded && controlsVisible && !docked
                                ? VideoPlayerControlMetrics.utilityHitSize * 1.5 : 0
                        )
                        .frame(width: frame.width, height: frame.height)
                        .clipped()
                        .position(x: frame.midX, y: frame.midY)
                    }
                }
                .overlay {
                    if !docked {
                        chrome
                            .opacity(controlsVisible || !isInteractive ? 1 : 0)
                            .allowsHitTesting(controlsVisible || !isInteractive)
                    }
                }
        }

        private var usesTabletop: Bool { tabletopFold != nil && isExpanded && isInteractive }
        private var docked: Bool { usesTabletop || (isExpanded && controller.visualFilter.isEditing) }

        private var mediaPane: some View {
            Color.clear
                .anchorPreference(key: VideoStageBounds.self, value: .bounds) { $0 }
                .accessibilityHidden(true)
        }

        @ViewBuilder
        private var dockLayout: some View {
            if let fold = tabletopFold, usesTabletop {
                VStack(spacing: 0) {
                    mediaPane.frame(height: max(0, fold.minY))
                    Color.black.frame(height: fold.height).accessibilityHidden(true)
                    if controller.visualFilter.isEditing {
                        filterPanel
                    } else {
                        VideoTabletopControlPanel(
                            controller: controller,
                            title: title,
                            trickplayPlaylistPath: trickplayPlaylistPath,
                            trickplayFrameLoader: trickplayFrameLoader,
                            onExitFullscreen: onFullscreen,
                            onDismiss: onDismiss
                        )
                    }
                }
            } else if !docked {
                mediaPane
            } else if horizontalSizeClass == .compact {
                GeometryReader { proxy in
                    if verticalSizeClass == .compact {
                        HStack(spacing: 0) {
                            mediaPane
                            filterPanel.frame(width: proxy.size.width * 0.44)
                        }
                    } else {
                        VStack(spacing: 0) {
                            mediaPane.frame(height: proxy.size.height * 0.38)
                            filterPanel
                        }
                    }
                }
            } else {
                PrismediaArrangedPanes {
                    mediaPane
                } secondary: {
                    filterPanel
                }
            }
        }

        private var filterPanel: some View {
            VideoFilterPanel(controller: controller, session: controller.visualFilter)
        }

        private func videoStage(
            rotation: VideoPictureRotation = VideoPictureRotation(),
            subtitleBottomInset: CGFloat
        ) -> some View {
            ZStack {
                Color.black
                VideoPicture(rotation: rotation) {
                    VideoPlayerRenderSurface(controller: controller)
                }
                VideoSubtitlePlaybackOverlay(
                    assContents: controller.activeAssSubtitleContents,
                    content: controller.activeSubtitleContent,
                    appearance: controller.subtitleAppearance,
                    player: controller.player,
                    additionalBottomInset: subtitleBottomInset
                )
                .allowsHitTesting(false)
                gestureLayer

                if isInteractive && (controller.isWaiting || controller.isAwaitingVideoFrame) {
                    VStack(spacing: PrismediaSpacing.medium) {
                        ProgressView()
                            .tint(artworkPrimaryAccent)
                        Text("Loading video…")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(PrismediaColor.onMedia.opacity(0.82))
                    }
                    .allowsHitTesting(false)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("video-player.loading")
                }
            }
        }

        /// Changes whenever the hide countdown should start over, including when a scrub ends.
        private var autoHideTaskIdentity: String {
            "\(ObjectIdentifier(controller))-\(controller.isPlaying)-\(isScrubbing)-\(chromeActivityGeneration)-\(voiceOverEnabled)"
        }

        private var gestureLayer: some View {
            HStack(spacing: 0) {
                VideoGestureRegion(controller: controller, side: .left, onSingleTap: revealOrToggleChrome)
                VideoGestureRegion(controller: controller, side: .right, onSingleTap: revealOrToggleChrome)
            }
            .allowsHitTesting(isInteractive)
        }

        private var fullscreenDismissGesture: some Gesture {
            DragGesture(minimumDistance: 24)
                .onEnded { value in
                    guard isExpanded, !isScrubbing, !controller.visualFilter.isEditing,
                        VideoPlayerGesturePolicy.shouldDismissFullscreen(translation: value.translation)
                    else { return }
                    onDismiss?()
                }
        }

        private var chrome: some View {
            ZStack {
                LinearGradient(
                    colors: [.black.opacity(showsExpandedChrome ? 0.58 : 0.28), .clear, .black.opacity(0.78)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .allowsHitTesting(false)

                // Reserve the scrubber's entire hit region, including in short inline players.
                VStack(spacing: 0) {
                    if showsExpandedChrome { expandedHeader }
                    Spacer(minLength: 0)
                    if isInteractive {
                        transportControls
                    } else {
                        VStack(spacing: PrismediaSpacing.medium) {
                            ProgressView().tint(artworkPrimaryAccent)
                            Text("Preparing video…")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(PrismediaColor.onMedia.opacity(0.82))
                        }
                    }
                    Spacer(minLength: 0)
                    if isInteractive { bottomChrome }
                }
                .padding(showsExpandedChrome ? PrismediaSpacing.extraLarge : PrismediaSpacing.small)
                .padding(.leading, max(0, bookFold?.maxX ?? 0))
            }
        }

        private var transportControls: some View {
            PrismediaGlassButtonGroup(spacing: showsExpandedChrome ? PrismediaSpacing.section : PrismediaSpacing.large) {
                transportButton(systemImage: "gobackward.10", size: showsExpandedChrome ? 44 : 36) {
                    controller.skip(by: -10)
                }
                .accessibilityLabel("Back 10 Seconds")
                transportButton(
                    systemImage: controller.isPlaying || controller.isWaiting ? "pause.fill" : "play.fill",
                    size: showsExpandedChrome ? 62 : 50,
                    prominent: true,
                    action: controller.togglePlayback
                )
                .accessibilityLabel(
                    controller.isPlaying || controller.isWaiting ? "Pause" : "Play"
                )
                .accessibilityIdentifier(
                    controller.isPlaying || controller.isWaiting
                        ? "video-detail.pause"
                        : "video-detail.play"
                )
                transportButton(systemImage: "goforward.10", size: showsExpandedChrome ? 44 : 36) {
                    controller.skip(by: 10)
                }
                .accessibilityLabel("Forward 10 Seconds")
            }
        }

        private func transportButton(
            systemImage: String,
            size: CGFloat,
            prominent: Bool = false,
            action: @escaping () -> Void
        ) -> some View {
            Button {
                showControls()
                action()
            } label: {
                Image(systemName: systemImage)
                    .font(.system(size: prominent ? size * 0.38 : size * 0.34, weight: .bold))
                    .frame(width: size, height: size)
                    .glassEffect(
                        prominent
                            ? .regular.tint(artworkPrimaryAccent).interactive()
                            : .regular.interactive(),
                        in: .circle
                    )
                    .frame(
                        minWidth: VideoPlayerControlMetrics.utilityHitSize,
                        minHeight: VideoPlayerControlMetrics.utilityHitSize
                    )
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .buttonBorderShape(.circle)
        }

        private var expandedHeader: some View {
            HStack(spacing: PrismediaSpacing.small) {
                if let onDismiss {
                    utilityButton(systemImage: "xmark", accessibilityLabel: "Exit Full Screen", action: onDismiss)
                }
                VStack(alignment: .leading, spacing: PrismediaSpacing.extraExtraSmall) {
                    Text(title)
                        .font(.headline.weight(.semibold))
                        .lineLimit(2)
                    if !badges.isEmpty {
                        let labels = badges.map(\.label)
                        let summary = labels.joined(separator: " · ")
                        ViewThatFits(in: .horizontal) {
                            Text(summary).fixedSize(horizontal: true, vertical: false)
                            Text(labels.prefix(2).joined(separator: " · "))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .font(.caption.weight(.medium))
                        .foregroundStyle(PrismediaColor.onMedia.opacity(0.76))
                        .accessibilityLabel(summary)
                    }
                }
                .foregroundStyle(PrismediaColor.onMedia)
                .frame(maxWidth: .infinity, alignment: .leading)
                if isInteractive, controller.visualFilter.available {
                    Menu {
                        VideoFilterChoices(session: controller.visualFilter, onInteraction: showControls)
                    } label: {
                        utilityIcon(systemImage: controller.visualFilter.active ? "camera.filters" : "slider.horizontal.3")
                    }
                    .accessibilityLabel("Picture Settings")
                    .accessibilityValue(controller.visualFilter.active ? "On" : "Off")
                    .accessibilityIdentifier("video-player.filters")
                }
                if isInteractive, !controller.markers.isEmpty {
                    Menu {
                        VideoMarkerChoices(controller: controller, onSelection: showControls)
                    } label: {
                        utilityIcon(systemImage: "bookmark")
                    }
                    .accessibilityLabel("Markers")
                    .accessibilityIdentifier("video-player.markers")
                }
            }
        }

        private var bottomChrome: some View {
            VStack(spacing: 0) {
                VideoPlaybackTimeline(
                    controller: controller,
                    trickplayPlaylistPath: trickplayPlaylistPath,
                    trickplayFrameLoader: trickplayFrameLoader,
                    onScrubbingChanged: { scrubbing in
                        isScrubbing = scrubbing
                        if scrubbing { controlsVisible = true }
                    }
                )
                HStack(spacing: PrismediaSpacing.extraSmall) {
                    VideoPositionReadout(currentTime: controller.currentTime, duration: controller.duration)
                    Spacer(minLength: 0)
                    PrismediaGlassButtonGroup(spacing: PrismediaSpacing.extraSmall) {
                        #if os(iOS)
                            if controller.renderer == .native {
                                utilityButton(
                                    systemImage: "pip.enter",
                                    accessibilityLabel: "Start Picture in Picture",
                                    action: controller.startPictureInPicture
                                )
                            }
                        #endif
                        playbackOptionsMenu
                        if isExpanded {
                            utilityButton(systemImage: "rotate.right", accessibilityLabel: "Rotate Video") {
                                rotation.turnClockwise()
                                showControls()
                            }
                            .accessibilityValue("\(rotation.degrees)°")
                            .accessibilityHint("Turns the picture clockwise by 90 degrees")
                            .accessibilityIdentifier("video-player.rotate")
                        }
                        if !isExpanded || onDismiss == nil {
                            utilityButton(
                                systemImage: isExpanded ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right",
                                accessibilityLabel: isExpanded ? "Exit Full Screen" : "Enter Full Screen",
                                action: onFullscreen
                            )
                        }
                    }
                }
            }
        }

        private var playbackOptionsMenu: some View {
            Menu {
                if !showsExpandedChrome, controller.visualFilter.available {
                    Menu("Picture Settings", systemImage: "camera.filters") {
                        VideoFilterChoices(session: controller.visualFilter, onInteraction: showControls)
                    }
                }
                if !showsExpandedChrome, !controller.markers.isEmpty {
                    Menu("Markers", systemImage: "bookmark") {
                        VideoMarkerChoices(controller: controller, onSelection: showControls)
                    }
                }
                Menu("Video Size", systemImage: "rectangle.arrowtriangle.2.outward") {
                    ForEach(VideoScalingMode.allCases) { mode in
                        menuChoice(mode.label, selected: controller.videoScalingMode == mode) {
                            controller.setVideoScalingMode(mode)
                        }
                    }
                }

                Menu("Subtitles", systemImage: "captions.bubble") {
                    ForEach(controller.subtitleChoices) { choice in
                        menuChoice(
                            choice.title,
                            selected: controller.selectedSubtitleChoiceID == choice.id
                        ) {
                            Task { await controller.selectSubtitle(id: choice.id) }
                        }
                    }
                }

                Menu("Audio", systemImage: "waveform") {
                    if controller.audioChoices.isEmpty {
                        menuChoice("Default", selected: true) {}
                            .disabled(true)
                    } else {
                        ForEach(controller.audioChoices) { choice in
                            menuChoice(
                                choice.title,
                                selected: controller.selectedAudioChoiceID == choice.id
                            ) {
                                Task { await controller.selectAudio(id: choice.id) }
                            }
                        }
                    }
                }

                Menu("Playback Speed", systemImage: "speedometer") {
                    ForEach(VideoPlaybackSettings.availableRates, id: \.self) { rate in
                        menuChoice(
                            VideoPlaybackSettings.label(for: rate),
                            selected: controller.playbackRate == rate
                        ) {
                            controller.setPlaybackRate(rate)
                        }
                    }
                }
            } label: {
                utilityIcon(systemImage: "slider.horizontal.3")
            }
            .menuActionDismissBehavior(.enabled)
            .accessibilityLabel("Playback Options")
        }

        private func menuChoice(
            _ title: String,
            selected: Bool,
            action: @escaping () -> Void
        ) -> some View {
            Button {
                showControls()
                action()
            } label: {
                if selected {
                    Label(title, systemImage: "checkmark")
                } else {
                    Text(title)
                }
            }
        }

        private func utilityButton(
            systemImage: String,
            accessibilityLabel: String,
            action: @escaping () -> Void
        ) -> some View {
            Button(action: action) { utilityIcon(systemImage: systemImage) }
                .buttonStyle(.plain)
                .accessibilityLabel(accessibilityLabel)
        }

        private func utilityIcon(systemImage: String) -> some View {
            Image(systemName: systemImage)
                .font(.headline.bold())
                .foregroundStyle(PrismediaColor.onMedia)
                .frame(
                    width: VideoPlayerControlMetrics.utilityVisualSize,
                    height: VideoPlayerControlMetrics.utilityVisualSize
                )
                .glassEffect(.regular.interactive(), in: .circle)
                .frame(
                    width: VideoPlayerControlMetrics.utilityHitSize,
                    height: VideoPlayerControlMetrics.utilityHitSize
                )
                .contentShape(Rectangle())
        }

        private func revealOrToggleChrome() {
            guard isInteractive, !voiceOverEnabled else { return }
            if controlsVisible {
                controlsVisible = false
            } else {
                showControls()
            }
        }

        private func showControls() {
            controlsVisible = true
            chromeActivityGeneration &+= 1
        }

        private func scheduleAutoHide() async {
            guard !voiceOverEnabled,
                VideoPlayerChromePolicy.shouldAutoHide(
                    isPlaying: controller.isPlaying,
                    optionsPresented: controller.visualFilter.isEditing,
                    isScrubbing: isScrubbing
                )
            else {
                controlsVisible = true
                return
            }
            #if os(macOS)
                try? await Task.sleep(for: .seconds(3))
            #else
                try? await Task.sleep(for: .seconds(2.4))
            #endif
            guard !Task.isCancelled,
                VideoPlayerChromePolicy.shouldAutoHide(
                    isPlaying: controller.isPlaying,
                    optionsPresented: controller.visualFilter.isEditing,
                    isScrubbing: isScrubbing
            )
            else { return }
            controlsVisible = false
        }

        #if os(macOS)
            private func pointerMovedOverPlayer() {
                hasKeyboardFocus = true
                controlsVisible = true
                chromeActivityGeneration &+= 1
            }

            private func togglePlaybackFromKeyboard() -> KeyPress.Result {
                guard isInteractive else { return .ignored }
                controlsVisible = true
                controller.togglePlayback()
                return .handled
            }

            private func skipFromKeyboard(by seconds: Double) -> KeyPress.Result {
                guard isInteractive else { return .ignored }
                controlsVisible = true
                controller.skip(by: seconds)
                return .handled
            }

            private func dismissFromKeyboard() -> KeyPress.Result {
                if controller.visualFilter.isEditing {
                    controller.visualFilter.cancel()
                    return .handled
                }
                guard isExpanded, let onDismiss else { return .ignored }
                onDismiss()
                return .handled
            }
        #endif
    }

    #if DEBUG
        #Preview("Custom Native Video Chrome") {
            let id = UUID(uuidString: "A57450E8-AC6C-4930-9C1E-B3995675D702")!
            let controller = VideoPlaybackController(videoID: id, service: VideoPlaybackPreviewService())
            PrismediaVideoPlayerView(
                controller: controller,
                title: "Signal in the Static",
                isInteractive: true,
                isExpanded: false,
                trickplayPlaylistPath: nil,
                trickplayFrameLoader: nil,
                onFullscreen: {}
            )
            .aspectRatio(16 / 9, contentMode: .fit)
            .background(Color.black)
        }
    #endif
#endif
