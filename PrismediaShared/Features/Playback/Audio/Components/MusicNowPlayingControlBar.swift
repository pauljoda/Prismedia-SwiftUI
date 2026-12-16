#if os(iOS) || os(macOS)
    import SwiftUI

    struct MusicNowPlayingControlBar: View {
        @Environment(MusicPlayerController.self) private var controller

        let presentation: MusicNowPlayingPresentation
        let selectedTint: Color
        /// False where the queue already shows beside the player.
        var showsQueueButton = true
        let onToggleQueue: () -> Void

        var body: some View {
            PrismediaGlassButtonGroup(spacing: PrismediaSpacing.medium) {
                #if os(iOS)
                    MusicRoutePicker()
                        .glassEffect(.regular.interactive(), in: .circle)
                        .accessibilityLabel("Choose Audio Output")
                #endif

                HStack(spacing: PrismediaSpacing.large) {
                    shuffleButton
                    repeatButton
                }
                .frame(maxWidth: .infinity)

                if showsQueueButton {
                    queueButton
                }
            }
        }

        @ViewBuilder
        private var shuffleButton: some View {
            if controller.queue.isShuffled {
                shuffleControl
                    .buttonStyle(.glassProminent)
                    .tint(selectedTint)
            } else {
                shuffleControl
                    .buttonStyle(.glass)
            }
        }

        @ViewBuilder
        private var repeatButton: some View {
            if controller.queue.repeatMode == .off {
                repeatControl
                    .buttonStyle(.glass)
            } else {
                repeatControl
                    .buttonStyle(.glassProminent)
                    .tint(selectedTint)
            }
        }

        private var shuffleControl: some View {
            Button {
                withoutMusicControlAnimation {
                    controller.setShuffleEnabled(!controller.queue.isShuffled)
                }
            } label: {
                Image(systemName: "shuffle")
                    .padding(PrismediaSpacing.small)
                    .frame(maxWidth: .infinity)
            }
            .buttonBorderShape(.capsule)
            .disabled(controller.context?.preservesQueueOrder == true)
            .accessibilityLabel(shuffleLabel)
            .accessibilityValue(controller.queue.isShuffled ? "On" : "Off")
            .accessibilityIdentifier("music.shuffle")
        }

        private var repeatControl: some View {
            Button {
                withoutMusicControlAnimation(controller.cycleRepeatMode)
            } label: {
                Image(systemName: repeatSystemImage)
                    .padding(PrismediaSpacing.small)
                    .frame(maxWidth: .infinity)
            }
            .buttonBorderShape(.capsule)
            .accessibilityLabel(repeatLabel)
            .accessibilityValue(repeatValue)
            .accessibilityIdentifier("music.repeat")
        }

        private var queueButton: some View {
            Button(action: onToggleQueue) {
                Image(
                    systemName: presentation == .queue
                        ? "list.bullet.circle.fill"
                        : "list.bullet"
                )
                .padding(PrismediaSpacing.small)
            }
            .buttonBorderShape(.circle)
            .buttonStyle(.glass)
            .accessibilityValue("\(controller.upNextEntries.count) upcoming")
            .accessibilityLabel(presentation == .queue ? "Show Now Playing" : "Show Queue")
            .accessibilityIdentifier("music.queue-button")
        }

        private var shuffleLabel: String {
            if controller.context?.preservesQueueOrder == true {
                return "Shuffle unavailable. This queue plays in source order"
            }
            return controller.queue.isShuffled ? "Turn Shuffle Off" : "Turn Shuffle On"
        }

        private var repeatSystemImage: String {
            controller.queue.repeatMode == .one ? "repeat.1" : "repeat"
        }

        private var repeatLabel: String {
            switch controller.queue.repeatMode {
            case .off: "Set Repeat All"
            case .all: "Set Repeat One"
            case .one: "Turn Repeat Off"
            }
        }

        private var repeatValue: String {
            switch controller.queue.repeatMode {
            case .off: "Off"
            case .all: "All"
            case .one: "One"
            }
        }
    }

    #if DEBUG
        #Preview("Now Playing Controls") {
            @Previewable @State var controller = MusicPreviewData.controller()
            MusicNowPlayingControlBar(
                presentation: .player,
                selectedTint: PrismediaColor.accent,
                onToggleQueue: {}
            )
            .environment(controller)
            .padding()
            .background(PrismediaBackdrop())
        }
    #endif
#endif
