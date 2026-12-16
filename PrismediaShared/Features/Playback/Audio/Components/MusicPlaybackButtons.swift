#if os(iOS) || os(macOS) || os(tvOS)
    import SwiftUI

    struct MusicPlaybackButtons: View {
        @Environment(\.dynamicTypeSize) private var dynamicTypeSize
        #if os(iOS)
            @Environment(\.horizontalSizeClass) private var horizontalSizeClass
        #endif

        let loadingMode: MusicQueueStartMode?
        let isDisabled: Bool
        var identifier = "music.library"
        var primaryTint: Color?
        var activePlayer: MusicPlayerController?
        let action: (MusicQueueStartMode) -> Void

        var body: some View {
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(spacing: PrismediaSpacing.medium) {
                        playButton
                        shuffleButton
                    }
                } else {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: PrismediaSpacing.medium) {
                            playButton
                            shuffleButton
                        }
                        .fixedSize(horizontal: hugsLabels, vertical: false)
                        VStack(spacing: PrismediaSpacing.medium) {
                            playButton
                            shuffleButton
                        }
                    }
                }
            }
            .font(.subheadline.weight(.semibold))
            .controlSize(.large)
            .frame(maxWidth: .infinity, alignment: .leading)
            .disabled(loadingMode != nil || isDisabled)
        }

        private var hugsLabels: Bool {
            #if os(iOS)
                horizontalSizeClass == .regular && identifier == "music.library"
            #else
                false
            #endif
        }

        private var playButton: some View {
            PrismediaButton(
                activePlayer.map { $0.isPlaying ? "Pause" : "Resume" } ?? "Play",
                systemImage: activePlayer?.isPlaying == true ? "pause.fill" : "play.fill",
                variant: .prominent,
                form: .fill,
                primaryTint: primaryTint,
                isLoading: loadingMode == .ordered
            ) {
                if let activePlayer {
                    if activePlayer.isPlaying { activePlayer.pause() }
                    else { activePlayer.resume() }
                } else {
                    action(.ordered)
                }
            }
            .accessibilityIdentifier("\(identifier).play")
        }

        private var shuffleButton: some View {
            PrismediaButton(
                "Shuffle",
                systemImage: "shuffle",
                form: .fill,
                isLoading: loadingMode == .shuffled
            ) {
                action(.shuffled)
            }
            .accessibilityIdentifier("\(identifier).shuffle")
        }
    }

    #if DEBUG
        #Preview("Music Playback Buttons · Dark") {
            PreviewShell {
                MusicPlaybackButtons(loadingMode: nil, isDisabled: false) { _ in }
                    .padding()
                    .background(PrismediaBackdrop())
            }
            .preferredColorScheme(.dark)
        }

        #Preview("Music Playback Buttons · Accessibility") {
            PreviewShell {
                MusicPlaybackButtons(loadingMode: .shuffled, isDisabled: false) { _ in }
                    .padding()
                    .background(PrismediaBackdrop())
            }
            .environment(\.dynamicTypeSize, .accessibility3)
        }
    #endif
#endif
