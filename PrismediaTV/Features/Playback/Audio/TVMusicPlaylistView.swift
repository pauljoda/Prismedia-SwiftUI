#if os(tvOS)
    import SwiftUI

    /// Resolve only music from the collection, leaving its mixed-media grid intact.
    struct TVMusicPlaylistView: View {
        let detail: EntityDetail
        let loader: MusicCollectionQueueLoader
        @State private var phase = MusicCollectionPlaybackPhase.loading
        @State private var retry = 0

        var body: some View {
            Group {
                switch phase {
                case .loading:
                    ProgressView("Loading playlist")
                case .content(let snapshot):
                    TVMusicDetailView(detail: detail, selectedTrackID: nil, playlist: snapshot.playlistTracks)
                case .empty:
                    ContentUnavailableView("No playable songs", systemImage: "music.note.list")
                case .failure(let reason):
                    ContentUnavailableView {
                        Label("Couldn’t load playlist", systemImage: "music.note.list")
                    } description: {
                        Text(reason)
                    } actions: {
                        Button("Try Again") { retry += 1 }
                    }
                }
            }
            .task(id: retry) {
                phase = .loading
                do {
                    let result = try await loader.load(collectionID: detail.id)
                    guard !Task.isCancelled else { return }
                    phase = result.playlistTracks.isEmpty ? .empty : .content(result)
                } catch {
                    if !Task.isCancelled { phase = .failure(error.localizedDescription) }
                }
            }
        }
    }

    #if DEBUG
        #Preview("Playlist") {
            PreviewShell {
                TVMusicDetailView(
                    detail: EntityDetail(
                        id: UUID(), kind: .collection, title: "Evening Listening",
                        parentEntityID: nil, sortOrder: nil, hasSourceMedia: false,
                        capabilities: [], childrenByKind: [], relationships: []
                    ),
                    selectedTrackID: nil, playlist: MusicPreviewData.tracks
                )
                .environment(MusicPreviewData.controller())
            }
        }
    #endif
#endif
