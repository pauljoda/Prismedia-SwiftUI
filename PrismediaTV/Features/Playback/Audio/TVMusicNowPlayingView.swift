#if os(tvOS)
    import SwiftUI

    /// Browsing and the full player share one queue. Returning to the library leaves playback running.
    struct TVMusicNowPlayingView: View {
        @Environment(\.dismiss) private var dismiss
        @State private var palette: ArtworkPalette?
        @FocusState private var playFocused: Bool
        let player: MusicPlayerController

        var body: some View {
            if let track = player.currentTrack {
                MusicBrowseBackdrop(
                    artworkPath: track.artworkPath, previewPath: nil, fallbackSeed: track.title,
                    systemImage: "music.note", palette: $palette
                ) {
                    HStack(spacing: PrismediaLayout.televisionContentInset) {
                        VStack(spacing: PrismediaSpacing.extraExtraLarge) {
                            RemotePosterImage(
                                path: track.artworkPath, fallbackSeed: track.title, systemImage: "music.note"
                            )
                            .environment(\.prismediaPaper, .paper(for: .audioTrack))
                            .aspectRatio(1, contentMode: .fit)
                            .clipShape(.rect(cornerRadius: PrismediaRadius.panel))
                            .accessibilityHidden(true)
                            VStack(spacing: PrismediaSpacing.small) {
                                Text(track.title).font(.title.bold())
                                if let message = player.errorMessage {
                                    Text(message)
                                } else {
                                    Text([track.artist, track.album].compactMap { $0 }.joined(separator: " · "))
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            timeline
                            controls
                        }
                        .frame(maxWidth: .infinity)
                        .focusSection()
                        TVMusicQueueView(player: player)
                            .frame(maxWidth: .infinity)
                            .focusSection()
                    }
                    .padding(.horizontal, PrismediaLayout.televisionContentInset)
                    .padding(.vertical, PrismediaSpacing.screen)
                }
                .onAppear { playFocused = true }
                .onPlayPauseCommand(perform: toggle)
                .onExitCommand { dismiss() }
            }
        }

        private var timeline: some View {
            let duration = player.currentTrackDuration
            return VStack(spacing: PrismediaSpacing.small) {
                ProgressView(value: min(max(0, player.elapsedTime), max(1, duration)), total: max(1, duration))
                    .tint(PrismediaColor.onMedia)
                HStack {
                    Text(MusicPresentation.clockTime(player.elapsedTime))
                    Spacer()
                    if duration > 0 { Text(MusicPresentation.clockTime(duration)) }
                }
                .font(.caption.monospacedDigit())
            }
        }

        private var controls: some View {
            HStack(spacing: PrismediaSpacing.large) {
                Button(player.queue.isShuffled ? "Turn Shuffle Off" : "Shuffle", systemImage: "shuffle") {
                    player.setShuffleEnabled(!player.queue.isShuffled)
                }
                .buttonStyle(.bordered)
                .accessibilityValue(player.queue.isShuffled ? "On" : "Off")
                .opacity(player.queue.isShuffled ? 1 : 0.72)
                Button("Previous", systemImage: "backward.fill", action: player.skipToPrevious)
                    .disabled(!player.canSkipToPrevious)
                Button(player.isPlaying ? "Pause" : "Play", systemImage: player.isPlaying ? "pause.fill" : "play.fill", action: toggle)
                    .focused($playFocused)
                    .accessibilityIdentifier("tv.now-playing.play")
                Button("Next", systemImage: "forward.fill", action: player.skipToNext)
                    .disabled(!player.canSkipToNext)
                    .accessibilityIdentifier("tv.now-playing.next")
                Button("Repeat", systemImage: player.queue.repeatMode == .one ? "repeat.1" : "repeat", action: player.cycleRepeatMode)
                    .accessibilityValue(player.queue.repeatMode == .off ? "Off" : player.queue.repeatMode == .one ? "One" : "All")
                    .opacity(player.queue.repeatMode == .off ? 0.72 : 1)
            }
            .labelStyle(.iconOnly)
        }

        private func toggle() {
            if player.isPlaying { player.pause() } else { player.resume() }
        }
    }

    #if DEBUG
        #Preview("TV Now Playing") {
            PreviewShell { TVMusicNowPlayingView(player: MusicPreviewData.controller()) }
        }
    #endif
#endif
