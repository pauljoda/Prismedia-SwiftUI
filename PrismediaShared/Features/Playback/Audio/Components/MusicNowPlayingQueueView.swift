#if os(iOS) || os(macOS)
    import SwiftUI

    struct MusicNowPlayingQueueView: View {
        @Environment(MusicPlayerController.self) private var controller
        @State private var confirmsClearHistory = false
        @State private var historyPullIsArmed = false
        @State private var currentQueuePullIsArmed = false

        let currentTrack: MusicTrack
        let artworkNamespace: Namespace.ID
        let artworkIsSource: Bool
        let isActive: Bool
        /// True where the queue shows beside the player, which already shows the
        /// current track: the queue drops its current-track header, puts History
        /// beside Up Next, and leaves a pull down to dismiss Now Playing.
        let isBesidePlayer: Bool
        @Binding var showsHistory: Bool
        let onShowPlayer: () -> Void
        let onNavigate: (EntityLink) -> Void
        let onAddToCollection: (() -> Void)?

        init(
            currentTrack: MusicTrack,
            artworkNamespace: Namespace.ID,
            artworkIsSource: Bool = true,
            isActive: Bool,
            isBesidePlayer: Bool = false,
            showsHistory: Binding<Bool>,
            onShowPlayer: @escaping () -> Void,
            onNavigate: @escaping (EntityLink) -> Void,
            onAddToCollection: (() -> Void)?
        ) {
            self.currentTrack = currentTrack
            self.artworkNamespace = artworkNamespace
            self.artworkIsSource = artworkIsSource
            self.isActive = isActive
            self.isBesidePlayer = isBesidePlayer
            _showsHistory = showsHistory
            self.onShowPlayer = onShowPlayer
            self.onNavigate = onNavigate
            self.onAddToCollection = onAddToCollection
        }

        var body: some View {
            ZStack {
                if showsHistory, !controller.queue.history.isEmpty {
                    historyPage
                        .transition(.move(edge: .top))
                } else {
                    currentQueuePage
                        .transition(.move(edge: .bottom))
                }
            }
            .onChange(of: currentTrack.id) {
                showsHistory = false
            }
            .onChange(of: controller.queue.history.isEmpty) {
                if controller.queue.history.isEmpty { showsHistory = false }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityIdentifier("music.queue")
        }

        /// History beside Up Next, only where the current-track header that usually carries it is gone.
        private var upNextHistoryAction: (() -> Void)? {
            guard isBesidePlayer, !controller.queue.history.isEmpty else { return nil }
            return { showHistory() }
        }

        private var currentQueuePage: some View {
            VStack(alignment: .leading, spacing: PrismediaSpacing.large) {
                if !isBesidePlayer {
                    MusicNowPlayingCurrentTrackView(
                        track: currentTrack,
                        title: controller.entryTitle,
                        artworkNamespace: artworkNamespace,
                        artworkIsSource: artworkIsSource,
                        showsContent: isActive,
                        hasHistory: !controller.queue.history.isEmpty,
                        onShowPlayer: onShowPlayer,
                        onShowHistory: showHistory,
                        onNavigate: onNavigate,
                        onAddToCollection: onAddToCollection
                    )
                    .accessibilityAction(named: "Show History", showHistory)
                }

                ScrollView {
                    MusicNowPlayingUpNextSection(
                        entries: controller.upNextEntries,
                        contextTitle: controller.context?.playbackOwnerTitle,
                        onShowHistory: upNextHistoryAction,
                        onSelect: controller.skipToUpcomingEntry
                    )
                    .opacity(isActive ? 1 : 0)
                    .padding(.bottom, PrismediaSpacing.large)
                }
                .scrollEdgeEffectStyle(.soft, for: .top)
                .scrollBounceBehavior(isBesidePlayer ? .basedOnSize : .always, axes: .vertical)
                .onScrollGeometryChange(for: Bool.self) { geometry in
                    geometry.contentOffset.y < -geometry.contentInsets.top - 52
                } action: { _, isPastThreshold in
                    if isPastThreshold, !isBesidePlayer { historyPullIsArmed = true }
                }
                .onScrollPhaseChange { oldPhase, newPhase in
                    guard oldPhase == .interacting || oldPhase == .tracking else { return }
                    guard newPhase != .interacting, newPhase != .tracking else { return }
                    guard historyPullIsArmed else { return }
                    historyPullIsArmed = false
                    showHistory()
                }
                .layoutPriority(1)
            }
            .padding(.horizontal, PrismediaSpacing.section)
            .padding(.bottom, PrismediaSpacing.large)
        }

        private var historyPage: some View {
            VStack(alignment: .leading, spacing: PrismediaSpacing.medium) {
                historyHeader

                ScrollView {
                    MusicNowPlayingHistorySection(history: controller.queue.history)
                        .padding(.horizontal, PrismediaSpacing.section)
                        .padding(.bottom, PrismediaSpacing.large)
                }
                .scrollEdgeEffectStyle(.soft, for: .top)
                .scrollBounceBehavior(.always, axes: .vertical)
                .onScrollGeometryChange(for: Bool.self) { geometry in
                    let topOffset = -geometry.contentInsets.top
                    let bottomOffset = max(
                        topOffset,
                        geometry.contentSize.height - geometry.containerSize.height
                            + geometry.contentInsets.bottom
                    )
                    return geometry.contentOffset.y > bottomOffset + 52
                } action: { _, isPastThreshold in
                    if isPastThreshold { currentQueuePullIsArmed = true }
                }
                .onScrollPhaseChange { oldPhase, newPhase in
                    guard oldPhase == .interacting || oldPhase == .tracking else { return }
                    guard newPhase != .interacting, newPhase != .tracking else { return }
                    guard currentQueuePullIsArmed else { return }
                    currentQueuePullIsArmed = false
                    showCurrent()
                }
                .layoutPriority(1)
            }
            .padding(.bottom, PrismediaSpacing.large)
            .accessibilityIdentifier("music.queue.history-page")
        }

        private var historyHeader: some View {
            HStack {
                Text("History")
                    .font(.title3.bold())

                Spacer()

                Button("Up Next", action: showCurrent)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("music.queue.show-current")

                Button("Clear History", systemImage: "trash") { confirmsClearHistory = true }
                    .labelStyle(.iconOnly)
                    .frame(width: PrismediaLayout.minimumHitTarget, height: PrismediaLayout.minimumHitTarget)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("music.queue.clear-history")
                    .confirmationDialog(
                        "Clear listening history?",
                        isPresented: $confirmsClearHistory,
                        titleVisibility: .visible
                    ) {
                        Button("Clear History", role: .destructive, action: clearHistory)
                    }
            }
            .padding(.horizontal, PrismediaSpacing.section)
        }

        private func resetPullState() {
            historyPullIsArmed = false
            currentQueuePullIsArmed = false
        }

        private func showHistory() {
            guard !controller.queue.history.isEmpty else { return }
            resetPullState()
            withAnimation(.snappy(duration: 0.36, extraBounce: 0.02)) {
                showsHistory = true
            }
        }

        private func showCurrent() {
            resetPullState()
            withAnimation(.snappy(duration: 0.36, extraBounce: 0.02)) {
                showsHistory = false
            }
        }

        private func clearHistory() {
            showCurrent()
            controller.clearHistory()
        }
    }

    #if DEBUG
        #Preview("Now Playing Queue") {
            @Previewable @Namespace var artworkNamespace
            @Previewable @State var controller = MusicPreviewData.controller()
            @Previewable @State var showsHistory = false
            MusicNowPlayingQueueView(
                currentTrack: MusicPreviewData.tracks[0],
                artworkNamespace: artworkNamespace,
                isActive: true,
                showsHistory: $showsHistory,
                onShowPlayer: {},
                onNavigate: { _ in },
                onAddToCollection: {}
            )
            .environment(controller)
            .environment(PrismediaPreviewData.model(signedIn: true))
            .background(PrismediaBackdrop())
        }
    #endif
#endif
