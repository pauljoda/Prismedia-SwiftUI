#if os(iOS) || os(macOS)
    import SwiftUI

    struct MusicTrackSectionsView: View {
        @Environment(\.artworkSecondaryText) private var artworkSecondaryText
        let sections: [MusicTrackSection]
        var selectedTrackID: UUID?
        var player: MusicPlayerController?
        var showsAlbum = true
        var isPlaylist = false
        let onPlay: (MusicTrack) -> Void
        var onShuffle: ((MusicTrack) -> Void)?
        let onAddToCollection: ((MusicTrack) -> Void)?

        var body: some View {
            ForEach(sections) { section in
                Section {
                    ForEach(Array(section.tracks.enumerated()), id: \.element.id) { index, track in
                        MusicTrackRowView(
                            track: track,
                            fallbackNumber: index + 1,
                            isSelected: track.id == selectedTrackID,
                            playbackActive: player?.currentTrack?.id == track.id ? player?.isPlaying : nil,
                            showsAlbum: showsAlbum,
                            isPlaylist: isPlaylist,
                            onPlay: { onPlay(track) },
                            onShuffle: onShuffle.map { action in { action(track) } },
                            onAddToCollection: onAddToCollection.map { action in
                                { action(track) }
                            }
                        )
                        .listRowBackground(Color.clear)
                    }
                } header: {
                    if let title = section.title {
                        Text(title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(artworkSecondaryText)
                    }
                }
            }
        }
    }

    #if DEBUG
        #Preview("Music Track Sections") {
            List {
                MusicTrackSectionsView(
                    sections: [
                        MusicTrackSection(
                            title: "Night Drive",
                            tracks: [MusicTrack(thumbnail: MusicCollectionPreviewLoader.track)]
                        )
                    ],
                    onPlay: { _ in },
                    onAddToCollection: nil
                )
            }
        }
    #endif
#endif
