#if os(iOS) || os(macOS)
    import SwiftUI

    struct MusicNowPlayingUpNextSection: View {
        @Environment(MusicPlayerController.self) private var controller
        @State private var confirmsClear = false

        let entries: [MusicQueueEntry]
        let contextTitle: String?
        /// Shows History beside the heading, where no current-track header above carries it.
        let onShowHistory: (() -> Void)?
        let onSelect: (MusicQueueEntry) -> Void

        init(
            entries: [MusicQueueEntry],
            contextTitle: String?,
            onShowHistory: (() -> Void)? = nil,
            onSelect: @escaping (MusicQueueEntry) -> Void
        ) {
            self.entries = entries
            self.contextTitle = contextTitle
            self.onShowHistory = onShowHistory
            self.onSelect = onSelect
        }

        var body: some View {
            LazyVStack(alignment: .leading, spacing: PrismediaSpacing.small) {
                header

                if entries.isEmpty {
                    Text(controller.playsChapters ? "No more chapters" : "No more songs in the queue")
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, minHeight: PrismediaLayout.minimumHitTarget, alignment: .leading)
                } else {
                    ForEach(entries.enumerated(), id: \.element.id) { index, entry in
                        HStack(spacing: PrismediaSpacing.extraSmall) {
                            Button {
                                onSelect(entry)
                            } label: {
                                MusicNowPlayingQueueTrackRow(
                                    track: entry.track,
                                    title: entry.title,
                                    showsDuration: !controller.playsChapters
                                )
                                .contentShape(.rect)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier(entryAccessibilityIdentifier(entry))

                            if controller.canEditMusicQueue {
                                actions(for: entry, at: index)
                            }
                        }
                    }
                }
            }
        }

        private var header: some View {
            HStack(spacing: PrismediaSpacing.small) {
                VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
                    Text("Up Next")
                        .font(.title3.bold())
                        .accessibilityIdentifier("music.queue.up-next")
                    if let subtitle {
                        Text(subtitle)
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 0)
                if let onShowHistory {
                    Button("History", action: onShowHistory)
                        .font(.subheadline.weight(.semibold))
                        .buttonStyle(.plain)
                        .frame(minHeight: PrismediaLayout.minimumHitTarget)
                        .accessibilityIdentifier("music.queue.show-history")
                }
                MusicSavePlaylistButton(player: controller)
                    .labelStyle(.iconOnly)
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                if controller.canEditMusicQueue, !entries.isEmpty {
                    Button("Clear Up Next", systemImage: "trash") { confirmsClear = true }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.plain)
                        .foregroundStyle(.secondary)
                        .frame(width: PrismediaLayout.minimumHitTarget, height: PrismediaLayout.minimumHitTarget)
                        .accessibilityIdentifier("music.queue.clear-upcoming")
                        .confirmationDialog("Clear Up Next?", isPresented: $confirmsClear, titleVisibility: .visible) {
                            Button("Clear Up Next", role: .destructive, action: controller.clearUpcomingTracks)
                        } message: {
                            Text("The current song and your listening history will stay in place.")
                        }
                }
            }
            .padding(.bottom, PrismediaSpacing.extraSmall)
        }

        private var subtitle: String? {
            if controller.playsChapters { return contextTitle }
            guard !entries.isEmpty else { return nil }
            let count = entries.count == 1 ? "1 song" : "\(entries.count) songs"
            let durations = entries.compactMap(\.track.duration).filter { $0.isFinite && $0 > 0 }
            guard durations.count == entries.count else { return count }
            return "\(count) · \(MusicPresentation.clockTime(durations.reduce(0, +)))"
        }

        private func actions(for entry: MusicQueueEntry, at index: Int) -> some View {
            Menu {
                if index > 0 {
                    Button("Play Next", systemImage: "text.insert") {
                        controller.moveUpcomingEntry(entry, by: -index)
                    }
                    if index > 1 {
                        Button("Move Up", systemImage: "arrow.up") {
                            controller.moveUpcomingEntry(entry, by: -1)
                        }
                    }
                }
                if index < entries.count - 1 {
                    Button("Move Down", systemImage: "arrow.down") {
                        controller.moveUpcomingEntry(entry, by: 1)
                    }
                }
                Button("Remove from Queue", systemImage: "minus.circle", role: .destructive) {
                    controller.removeUpcomingEntry(entry)
                }
            } label: {
                Label("Queue actions for \(entry.title)", systemImage: "ellipsis")
                    .labelStyle(.iconOnly)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: PrismediaLayout.minimumHitTarget, height: PrismediaLayout.minimumHitTarget)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("music.queue.actions.\(entry.id)")
        }

        private func entryAccessibilityIdentifier(_ entry: MusicQueueEntry) -> String {
            guard let chapter = entry.chapter else { return "music.queue.track.\(entry.track.id.uuidString)" }
            return "music.queue.chapter.\(chapter.markerID.uuidString)"
        }
    }

    #if DEBUG
        #Preview("Up Next") {
            MusicNowPlayingUpNextSection(
                entries: MusicPreviewData.tracks.map { MusicQueueEntry(track: $0, chapter: nil) },
                contextTitle: "1",
                onSelect: { _ in }
            )
            .environment(MusicPreviewData.controller())
            .environment(PrismediaPreviewData.model(signedIn: true))
            .padding()
            .background(PrismediaBackdrop())
        }
    #endif
#endif
