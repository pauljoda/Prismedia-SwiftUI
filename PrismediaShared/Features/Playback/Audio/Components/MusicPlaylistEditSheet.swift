#if os(iOS) || os(macOS)
    import SwiftUI

    /// Changes saved membership only. The current listening queue remains independent.
    struct MusicPlaylistEditSheet: View {
        @Environment(\.dismiss) private var dismiss
        @Environment(PrismediaAppEnvironment.self) private var environment
        @State private var tracks: [MusicTrack]
        @State private var pendingRemoval: MusicTrack?
        @State private var saving = false
        @State private var failure: String?
        let collectionID: UUID
        let editor: any MusicPlaylistEditing

        init(collectionID: UUID, tracks: [MusicTrack], editor: any MusicPlaylistEditing) {
            self.collectionID = collectionID
            _tracks = State(initialValue: tracks)
            self.editor = editor
        }

        var body: some View {
            NavigationStack {
                List {
                    Section {
                        ForEach(Array(tracks.enumerated()), id: \.element.id) { index, track in
                            HStack(spacing: PrismediaSpacing.small) {
                                MusicNowPlayingQueueTrackRow(track: track, showsDuration: false)
                                actions(track, at: index)
                            }
                        }
                        .onMove(perform: move)
                    } footer: {
                        Text("Changes are saved to this playlist. Your current queue stays the same.")
                    }
                }
                .disabled(saving)
                .prismediaScreenBackground()
                .navigationTitle("Edit Playlist")
                .prismediaInlineNavigationTitle()
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        if saving {
                            ProgressView()
                        } else {
                            PrismediaToolbarActionButton("Done", systemImage: "checkmark") { dismiss() }
                        }
                    }
                }
                .interactiveDismissDisabled(saving)
                .alert("Remove from Playlist?", isPresented: Binding(
                    get: { pendingRemoval != nil },
                    set: { if !$0 { pendingRemoval = nil } }
                ), presenting: pendingRemoval) { track in
                    Button("Remove", role: .destructive) { apply(.remove(track.id)) }
                    Button("Cancel", role: .cancel) {}
                } message: { track in
                    Text("“\(track.title)” will stay in your library.")
                }
                .alert("Couldn’t Update Playlist", isPresented: Binding(
                    get: { failure != nil },
                    set: { if !$0 { failure = nil } }
                )) {
                    Button("Reload") { dismiss() }
                } message: {
                    Text(failure ?? "")
                }
            }
        }

        private func actions(_ track: MusicTrack, at index: Int) -> some View {
            Menu {
                if index > 0 {
                    Button("Move Up", systemImage: "arrow.up") {
                        move(IndexSet(integer: index), index - 1)
                    }
                }
                if index + 1 < tracks.count {
                    Button("Move Down", systemImage: "arrow.down") {
                        move(IndexSet(integer: index), index + 2)
                    }
                }
                Button("Remove from Playlist", systemImage: "minus.circle", role: .destructive) {
                    pendingRemoval = track
                }
            } label: {
                Label("Edit \(track.title)", systemImage: "ellipsis")
                    .labelStyle(.iconOnly)
                    .frame(width: PrismediaLayout.minimumHitTarget, height: PrismediaLayout.minimumHitTarget)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("music.playlist.edit.\(track.id.uuidString)")
        }

        private func move(_ source: IndexSet, _ destination: Int) {
            var reordered = tracks
            reordered.move(fromOffsets: source, toOffset: destination)
            guard reordered != tracks else { return }
            apply(.reorder(reordered))
        }

        private func apply(_ mutation: MusicPlaylistMutation) {
            guard !saving else { return }
            saving = true
            Task {
                defer { saving = false }
                do {
                    guard let updated = try await editor.apply(mutation, collectionID: collectionID, displayed: tracks) else {
                        failure = "This playlist has changed. Reload it before editing again."
                        return
                    }
                    tracks = updated
                    environment.entityDidMutate()
                    if tracks.isEmpty { dismiss() }
                } catch {
                    failure = error.localizedDescription
                }
            }
        }
    }

    #if DEBUG
        #Preview("Edit Playlist") {
            PreviewShell(signedIn: true) {
                MusicPlaylistEditSheet(
                    collectionID: MusicCollectionPreviewLoader.collection.id,
                    tracks: MusicPreviewData.tracks,
                    editor: CollectionCreationPreviewService()
                )
            }
        }
    #endif
#endif
