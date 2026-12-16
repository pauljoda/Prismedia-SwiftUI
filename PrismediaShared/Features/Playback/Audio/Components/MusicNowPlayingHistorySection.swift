#if os(iOS) || os(macOS)
    import SwiftUI

    struct MusicNowPlayingHistorySection: View {
        @Environment(MusicPlayerController.self) private var controller
        let history: [MusicQueueHistoryEntry]

        var body: some View {
            LazyVStack(alignment: .leading, spacing: PrismediaSpacing.small) {
                ForEach(history.reversed()) { entry in
                    if controller.canEditMusicQueue {
                        HStack(spacing: PrismediaSpacing.extraSmall) {
                            Button {
                                controller.replay(entry.track)
                            } label: {
                                MusicNowPlayingQueueTrackRow(track: entry.track)
                                    .contentShape(.rect)
                            }
                            .buttonStyle(.plain)
                            .accessibilityHint("Plays this song again")
                            .accessibilityIdentifier("music.queue.replay.\(entry.id)")

                            Menu {
                                Button("Play Next", systemImage: "text.insert") {
                                    controller.playNext(entry.track)
                                }
                                Button("Add to Queue", systemImage: "text.append") {
                                    controller.addToQueue(entry.track)
                                }
                            } label: {
                                Label("Queue \(entry.track.title)", systemImage: "plus")
                                    .labelStyle(.iconOnly)
                                    .foregroundStyle(.secondary)
                                    .frame(width: PrismediaLayout.minimumHitTarget, height: PrismediaLayout.minimumHitTarget)
                                    .contentShape(.rect)
                            }
                            .buttonStyle(.plain)
                        }
                    } else {
                        MusicNowPlayingQueueTrackRow(track: entry.track, showsDuration: false)
                    }
                }
            }
            .accessibilityIdentifier("music.queue.history")
        }
    }

    #if DEBUG
        #Preview("Queue History") {
            MusicNowPlayingHistorySection(
                history: [
                    MusicQueueHistoryEntry(sequence: 0, track: MusicPreviewData.tracks[0]),
                    MusicQueueHistoryEntry(sequence: 1, track: MusicPreviewData.tracks[1]),
                ]
            )
            .environment(MusicPreviewData.controller())
            .environment(PrismediaPreviewData.model(signedIn: true))
            .padding()
            .background(PrismediaBackdrop())
        }
    #endif
#endif
