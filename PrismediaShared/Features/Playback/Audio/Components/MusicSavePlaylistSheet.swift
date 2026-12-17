import SwiftUI

/// Name and review the captured songs while the live queue can keep advancing.
struct MusicSavePlaylistSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(PrismediaAppEnvironment.self) private var environment
    @State private var title = ""
    @State private var request = MusicPlaylistSave()
    @State private var isSaving = false
    @State private var failure: String?
    @FocusState private var naming: Bool

    let playlist: MusicPlaylistSnapshot
    let writer: any MusicPlaylistWriting

    var body: some View {
        NavigationStack {
            List {
                Section {
                    TextField("Playlist name", text: $title)
                        .focused($naming)
                        .disabled(request.collection != nil || isSaving)
                        .accessibilityIdentifier("music.playlist.name")
                    #if os(tvOS)
                        submit.labelStyle(.titleAndIcon)
                    #endif
                } footer: {
                    Text(playlist.includesRepeats
                        ? "Private collection of the current song and Up Next. Repeated songs are saved once."
                        : "The current song and Up Next will be saved as a private collection.")
                }
                if let failure {
                    Text(failure).foregroundStyle(PrismediaColor.destructive)
                }
                Section(playlist.tracks.count == 1 ? "1 song" : "\(playlist.tracks.count) songs") {
                    ForEach(playlist.tracks) { track in
                        MusicNowPlayingQueueTrackRow(track: track, title: track.title, showsDuration: true)
                    }
                }
            }
            .navigationTitle("Save as Playlist")
            .prismediaScreenBackground()
            .interactiveDismissDisabled(isSaving)
            #if !os(tvOS)
                .prismediaInlineNavigationTitle()
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        PrismediaToolbarActionButton("Cancel", systemImage: "xmark") { dismiss() }
                            .disabled(isSaving)
                    }
                    ToolbarItem(placement: .confirmationAction) { submit }
                }
            #endif
        }
        .onAppear { naming = true }
    }

    @ViewBuilder private var submit: some View {
        if isSaving {
            ProgressView()
        } else {
            PrismediaToolbarActionButton(
                request.collection == nil ? "Save Playlist" : "Retry",
                systemImage: "checkmark"
            ) {
                isSaving = true
                Task { await save() }
            }
            .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .accessibilityIdentifier("music.playlist.save")
        }
    }

    private func save() async {
        failure = nil
        defer { isSaving = false }
        do {
            try await request.save(playlist, title: title, using: writer)
            environment.entityDidMutate()
            dismiss()
        } catch {
            if let collection = request.collection {
                environment.entityDidMutate()
                failure = "“\(collection.title)” was created. Retry to finish adding songs. \(error.localizedDescription)"
            } else {
                failure = error.localizedDescription
            }
        }
    }
}

#if DEBUG
    #Preview("Save as Playlist") {
        PreviewShell(signedIn: true) {
            MusicSavePlaylistSheet(
                playlist: MusicPlaylistSnapshot(tracks: MusicPreviewData.tracks),
                writer: CollectionCreationPreviewService()
            )
        }
    }
#endif
