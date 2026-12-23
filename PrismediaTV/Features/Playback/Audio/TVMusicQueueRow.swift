#if os(tvOS)
    import SwiftUI

    struct TVMusicQueueRow<Actions: View>: View {
        let track: MusicTrack
        let entryID: MusicQueueEntry.ID
        let focus: FocusState<MusicQueueEntry.ID?>.Binding
        let play: () -> Void
        @ViewBuilder let actions: () -> Actions

        var body: some View {
            HStack(spacing: PrismediaSpacing.extraLarge) {
                Button(action: play) {
                    HStack(spacing: PrismediaSpacing.large) {
                        RemotePosterImage(path: track.artworkPath, fallbackSeed: track.title, systemImage: "music.note")
                            .environment(\.prismediaPaper, .paper(for: .audioTrack))
                            .frame(width: 80, height: 80)
                            .clipShape(.rect(cornerRadius: PrismediaRadius.control))
                        VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
                            Text(track.title).font(.body.weight(.medium))
                            if let subtitle = track.artist ?? track.album {
                                Text(subtitle).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        if let duration = track.duration {
                            Text(MusicPresentation.clockTime(duration)).font(.caption.monospacedDigit())
                        }
                    }
                    .padding(PrismediaSpacing.small)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .focused(focus, equals: entryID)
                .accessibilityLabel("Play \(track.title)")
                Menu("More actions for \(track.title)", systemImage: "ellipsis", content: actions)
                    .labelStyle(.iconOnly)
            }
        }
    }

    #if DEBUG
        #Preview("TV queue row") {
            @Previewable @FocusState var focus: MusicQueueEntry.ID?
            PreviewShell {
                TVMusicQueueRow(track: MusicPreviewData.tracks[0], entryID: "preview", focus: $focus, play: {}) {
                    Text("Play Next")
                }
            }
        }
    #endif
#endif
