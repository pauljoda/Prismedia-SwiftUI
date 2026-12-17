import SwiftUI

extension EnvironmentValues {
    @Entry var musicPlaylistDraft: Binding<MusicPlaylistSnapshot?>? = nil
}

/// Opens a snapshot of the current song and Up Next, without stopping playback.
struct MusicSavePlaylistButton: View {
    @Environment(PrismediaAppEnvironment.self) private var environment
    @Environment(\.musicPlaylistDraft) private var draft
    @State private var localDraft: MusicPlaylistSnapshot?

    let player: MusicPlayerController

    var body: some View {
        if player.canEditMusicQueue, player.currentTrack != nil, let client = environment.client {
            Button {
                (draft ?? $localDraft).wrappedValue = MusicPlaylistSnapshot(queue: player.queue)
            } label: {
                Label("Save as Playlist", systemImage: "text.badge.plus")
                    #if !os(tvOS)
                        .frame(width: PrismediaLayout.minimumHitTarget, height: PrismediaLayout.minimumHitTarget)
                        .contentShape(.rect)
                    #endif
            }
            .accessibilityIdentifier("music.queue.save-playlist")
            .sheet(item: $localDraft) { snapshot in
                MusicSavePlaylistSheet(playlist: snapshot, writer: client)
                    .environment(environment)
            }
        }
    }
}

#if DEBUG
    #Preview("Save queue") {
        PreviewShell(signedIn: true) {
            MusicSavePlaylistButton(player: MusicPreviewData.controller())
        }
    }
#endif
