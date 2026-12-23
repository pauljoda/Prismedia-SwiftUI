#if os(tvOS)
    import SwiftUI

    /// One audio queue for the signed-in television shell, including searches
    /// and navigation between artists, albums and individual tracks.
    struct TVMusicPlaybackHost: ViewModifier {
        @Environment(\.videoPlaybackSession) private var videoSession
        @Environment(\.scenePhase) private var scenePhase
        @State private var controller: MusicPlayerController?
        @State private var showsPlayer = false
        let client: PrismediaAPIClient

        func body(content: Content) -> some View {
            Group {
                if let controller {
                    // tvOS scroll views can extend under a safe-area inset. Reserve
                    // the transport's actual height so the focused controls stay visible.
                    VStack(spacing: PrismediaSpacing.medium) {
                        content.environment(controller)
                        if let track = controller.currentTrack {
                            transport(controller, track: track)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .fullScreenCover(isPresented: $showsPlayer) {
                        TVMusicNowPlayingView(player: controller)
                    }
                    .onChange(of: controller.currentTrack == nil) { _, stopped in
                        if stopped { showsPlayer = false }
                    }
                    .onChange(of: videoSession?.activeController != nil) { _, active in
                        if active { controller.clearPlayback() }
                    }
                    .onChange(of: scenePhase) { _, phase in
                        if phase == .background { controller.pause() }
                    }
                } else {
                    ProgressView()
                }
            }
            .onChange(of: client.accessToken, initial: true) { _, _ in
                showsPlayer = false
                controller?.discardPlaybackState()
                controller = makeController()
            }
            .onDisappear { controller?.discardPlaybackState() }
        }

        private func makeController() -> MusicPlayerController {
            let engine = AVPlayerAudioPlaybackEngine()
            let player = MusicPlayerController(engine: engine, service: client)
            engine.onPlaybackEnded = { [weak player] in
                Task { @MainActor in await player?.handlePlaybackEnded() }
            }
            engine.onPlaybackFailed = { [weak player] in player?.handlePlaybackFailed() }
            engine.onNowPlayingProgressChanged = { [weak player, weak engine] in
                guard let engine else { return }
                player?.updatePlaybackProgress(
                    elapsedTime: engine.elapsedTime,
                    duration: engine.duration,
                    isAdvancing: engine.isPlaybackAdvancing
                )
            }
            return player
        }

        private func togglePlayback(_ player: MusicPlayerController) {
            if player.isPlaying {
                player.pause()
            } else {
                player.resume()
            }
        }

        private func transport(_ player: MusicPlayerController, track: MusicTrack) -> some View {
            HStack(spacing: PrismediaSpacing.extraExtraLarge) {
                Button {
                    showsPlayer = true
                } label: {
                    HStack(spacing: PrismediaSpacing.large) {
                        RemotePosterImage(path: track.artworkPath, fallbackSeed: track.title, systemImage: "music.note")
                            .environment(\.prismediaPaper, .paper(for: .audioTrack))
                            .frame(width: 72, height: 72)
                            .clipShape(.rect(cornerRadius: PrismediaRadius.control))
                        VStack(alignment: .leading) {
                            Text(track.title).font(.headline)
                            if let subtitle = player.errorMessage ?? track.artist ?? track.album {
                                Text(subtitle).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        if player.queue.isShuffled { Image(systemName: "shuffle") }
                        Label("Now Playing", systemImage: "list.bullet")
                            .labelStyle(.titleAndIcon)
                            .font(.callout)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("tv.music.now-playing")
                Text(MusicPresentation.clockTime(player.elapsedTime))
                    .font(.callout.monospacedDigit())
                Button("Previous", systemImage: "backward.fill", action: player.skipToPrevious)
                    .disabled(!player.queue.canGoPrevious)
                Button(
                    player.isPlaying ? "Pause" : "Play",
                    systemImage: player.isPlaying ? "pause.fill" : "play.fill",
                    action: { togglePlayback(player) }
                )
                Button("Next", systemImage: "forward.fill", action: player.skipToNext)
                    .disabled(!player.queue.canGoNext)
                Button("Stop", systemImage: "xmark", action: player.clearPlayback)
            }
            .labelStyle(.iconOnly)
            .padding(PrismediaSpacing.extraLarge)
            .background(.regularMaterial, in: .rect(cornerRadius: PrismediaRadius.panel))
            .padding(.horizontal, PrismediaLayout.televisionContentInset)
            .focusSection()
            .onPlayPauseCommand { togglePlayback(player) }
            .accessibilityIdentifier("tv.music.transport")
        }
    }
#endif
