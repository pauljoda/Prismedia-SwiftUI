#if os(tvOS)
    import SwiftUI

    /// The focused row plays immediately. Its adjacent menu edits only that occurrence.
    struct TVMusicQueueView: View {
        let player: MusicPlayerController
        @State private var history = false
        @State private var confirmingClear = false
        @State private var scrollTarget: MusicQueueEntry.ID?
        @FocusState private var focusedSong: MusicQueueEntry.ID?

        var body: some View {
            let upcoming = player.upNextEntries
            let recent = player.queue.history
            let empty = history ? recent.isEmpty : upcoming.isEmpty
            VStack(alignment: .leading, spacing: PrismediaSpacing.extraExtraLarge) {
                HStack {
                    Text("Now Playing").font(.title.bold())
                    Spacer()
                    MusicSavePlaylistButton(player: player)
                        .font(.callout)
                        .labelStyle(.iconOnly)
                    if !empty {
                        Button(history ? "Clear History" : "Clear Up Next", systemImage: "trash") {
                            confirmingClear = true
                        }
                        .font(.callout)
                        .labelStyle(.iconOnly)
                        .accessibilityIdentifier("tv.now-playing.clear")
                    }
                }
                Picker("Queue", selection: $history) {
                    Text("Up Next · \(upcoming.count)").tag(false)
                    Text("History · \(recent.count)").tag(true)
                }
                .pickerStyle(.segmented)
                if empty {
                    ContentUnavailableView(
                        history ? "No listening history" : "Nothing up next",
                        systemImage: history ? "clock" : "music.note.list",
                        description: Text(history ? "Played tracks appear here." : "Add a song from its track menu.")
                    )
                    .frame(maxHeight: .infinity)
                } else {
                    ScrollView {
                        LazyVStack(spacing: PrismediaSpacing.large) {
                            if history {
                                ForEach(recent.reversed()) { item in
                                    TVMusicQueueRow(track: item.track, entryID: item.id, focus: $focusedSong) {
                                        player.replay(item.track)
                                    } actions: {
                                        Button("Play Next", systemImage: "text.line.first.and.arrowtriangle.forward") {
                                            player.playNext(item.track)
                                        }
                                        Button("Add to Queue", systemImage: "text.append") {
                                            player.addToQueue(item.track)
                                        }
                                    }
                                }
                            } else {
                                ForEach(Array(upcoming.enumerated()), id: \.element.id) { index, entry in
                                    TVMusicQueueRow(track: entry.track, entryID: entry.id, focus: $focusedSong) {
                                        player.skipToUpcomingEntry(entry)
                                    } actions: {
                                        if index > 0 {
                                            Button("Play Next", systemImage: "arrow.up.to.line") {
                                                player.moveUpcomingEntry(entry, by: -index)
                                                scrollTarget = entry.id
                                                focusedSong = entry.id
                                            }
                                        }
                                        if index > 1 {
                                            Button("Move Up", systemImage: "arrow.up") {
                                                player.moveUpcomingEntry(entry, by: -1)
                                            }
                                        }
                                        if index + 1 < upcoming.count {
                                            Button("Move Down", systemImage: "arrow.down") {
                                                player.moveUpcomingEntry(entry, by: 1)
                                            }
                                        }
                                        Button("Remove from Queue", systemImage: "minus.circle", role: .destructive) {
                                            if upcoming.count > 1 {
                                                focusedSong = upcoming[index + 1 < upcoming.count ? index + 1 : index - 1].id
                                            }
                                            player.removeUpcomingEntry(entry)
                                        }
                                    }
                                }
                            }
                        }
                        .padding(.vertical, PrismediaSpacing.large)
                        .scrollTargetLayout()
                    }
                    .scrollPosition(id: $scrollTarget, anchor: .top)
                    .id(history)
                }
            }
            .confirmationDialog(
                history ? "Clear listening history?" : "Clear Up Next?",
                isPresented: $confirmingClear,
                titleVisibility: .visible
            ) {
                Button(history ? "Clear History" : "Clear Up Next", role: .destructive) {
                    if history { player.clearHistory() } else { player.clearUpcomingTracks() }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("The current song will keep playing.")
            }
        }
    }

    #if DEBUG
        #Preview("TV queue") {
            PreviewShell { TVMusicQueueView(player: MusicPreviewData.controller()) }
        }
    #endif
#endif
