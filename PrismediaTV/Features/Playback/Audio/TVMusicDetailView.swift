#if os(tvOS)
    import SwiftUI

    struct TVMusicDetailView: View {
        @Environment(PrismediaAppEnvironment.self) private var environment
        @Environment(MusicPlayerController.self) private var player
        @State private var palette: ArtworkPalette?
        @State private var parentArtist: String?
        @State private var loading: MusicQueueStartMode?
        @State private var errorMessage: String?
        let detail: EntityDetail
        let selectedTrackID: UUID?
        var playlist: [MusicTrack]?

        private var category: String {
            if playlist != nil {
                let mode = detail.capability(EntityCollectionConfigurationCapability.self)?.mode
                if mode == CollectionMode.dynamic.rawValue { return "Smart Playlist" }
                if mode == CollectionMode.hybrid.rawValue { return "Hybrid Playlist" }
                return "Playlist"
            }
            if isArtist { return "Artist" }
            return selectedTrackID == nil ? "Album" : "Track"
        }

        private var isArtist: Bool { detail.kind == .musicArtist }
        private var albums: [EntityThumbnail] { MusicEntityProjection.artistAlbums(detail) }
        private var tracks: [MusicTrack] {
            if let playlist { return playlist }
            return isArtist ? MusicEntityProjection.artistTracks(detail) : MusicEntityProjection.tracks(in: detail, artist: parentArtist)
        }
        private var selectedTrack: MusicTrack? {
            guard let selectedTrackID else { return nil }
            return tracks.first { $0.id == selectedTrackID }
        }
        private var artwork: String? {
            let presentation = EntityDetailPresentation(detail: detail)
            return selectedTrack?.artworkPath
                ?? presentation.images?.items.first { $0.kind == "portrait" }?.path
                ?? presentation.posterPath
                ?? playlist?.first?.artworkPath
                ?? albums.first?.bestCoverPath
        }
        private var subtitle: String {
            if let playlist {
                let count = playlist.count == 1 ? "1 song" : "\(playlist.count) songs"
                let durations = playlist.compactMap(\.duration).filter { $0.isFinite && $0 > 0 }
                guard durations.count == playlist.count else { return count }
                return "\(count) · \(MusicPresentation.clockTime(durations.reduce(0, +)))"
            }
            if isArtist { return albums.count == 1 ? "1 album" : "\(albums.count) albums" }
            if let track = selectedTrack {
                return [track.artist, track.album, track.duration.map(MusicPresentation.clockTime)]
                    .compactMap { $0 }.joined(separator: " · ")
            }
            return [tracks.first?.artist, MusicPresentation.albumFacts(detail: detail, tracks: tracks).secondary]
                .compactMap { $0 }.joined(separator: " · ")
        }

        var body: some View {
            MusicBrowseBackdrop(
                artworkPath: artwork, previewPath: nil, fallbackSeed: detail.title,
                systemImage: isArtist ? "music.mic" : "music.note", palette: $palette
            ) {
                HStack(alignment: .center, spacing: PrismediaLayout.televisionContentInset) {
                    ScrollView {
                        VStack(alignment: .leading, spacing: PrismediaSpacing.large) {
                            RemotePosterImage(
                                path: artwork, fallbackSeed: detail.title,
                                systemImage: isArtist ? "music.mic" : "music.note"
                            )
                            .frame(width: 340, height: 340)
                            .clipShape(.rect(cornerRadius: PrismediaRadius.panel))

                            Text(category)
                                .font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                            Text(selectedTrack?.title ?? detail.title)
                                .font(.title.bold())
                            HStack {
                                Text(subtitle)
                                    .font(.callout).foregroundStyle(.secondary)
                                if let playlist, player.canEditMusicQueue {
                                    Spacer()
                                    Menu("Playlist actions", systemImage: "ellipsis") {
                                        if player.currentTrack != nil {
                                            Button("Play Next", systemImage: "text.insert") {
                                                player.playNext(playlist)
                                            }
                                        }
                                        Button("Add to Queue", systemImage: "text.append") {
                                            player.addToQueue(playlist)
                                        }
                                    }
                                    .labelStyle(.iconOnly)
                                    .accessibilityIdentifier("tv.playlist.actions")
                                }
                            }
                            MusicPlaybackButtons(
                                loadingMode: loading,
                                isDisabled: (tracks.isEmpty && albums.isEmpty)
                                    || (selectedTrackID != nil && selectedTrack == nil),
                                identifier: "tv.music",
                                primaryTint: palette?.primary.color ?? PrismediaColor.accent,
                                activePlayer: player.musicDetailID == (selectedTrackID ?? detail.id) ? player : nil
                            ) { mode in
                                Task { await play(mode) }
                            }
                            .padding(.vertical, PrismediaSpacing.extraLarge)
                            if let errorMessage {
                                Text(errorMessage).font(.caption)
                            }
                        }
                        .padding(PrismediaSpacing.extraExtraLarge)
                    }
                    .frame(maxWidth: .infinity)
                    .focusSection()

                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: PrismediaSpacing.extraLarge) {
                            if isArtist, !albums.isEmpty {
                                Text("Albums").font(.title2.bold())
                                ForEach(albums) { album in
                                    NavigationLink(value: EntityLink(thumbnail: album, previewSubtitle: detail.title)) {
                                        HStack(spacing: PrismediaSpacing.large) {
                                            RemotePosterImage(
                                                path: album.bestCoverPath, fallbackSeed: album.title, systemImage: "music.note"
                                            )
                                            .frame(width: 92, height: 92)
                                            .clipShape(.rect(cornerRadius: PrismediaRadius.control))
                                            Text(album.title)
                                            Spacer()
                                            Image(systemName: "chevron.right")
                                        }
                                        .contentShape(.rect)
                                    }
                                }
                            }
                            if !tracks.isEmpty {
                                Text("Tracks").font(.title2.bold())
                                ForEach(Array(tracks.enumerated()), id: \.element.id) { index, track in
                                    Button {
                                        player.playMusicDetail(selectedTrackID ?? detail.id, tracks: tracks, startingAt: track.id, queueMode: .ordered)
                                    } label: {
                                        HStack(spacing: PrismediaSpacing.large) {
                                            if playlist != nil {
                                                RemotePosterImage(
                                                    path: track.artworkPath, fallbackSeed: track.title, systemImage: "music.note"
                                                )
                                                .frame(width: 76, height: 76)
                                                .clipShape(.rect(cornerRadius: PrismediaRadius.control))
                                                .accessibilityHidden(true)
                                            } else if player.currentTrack?.id == track.id || track.id == selectedTrackID {
                                                Image(systemName: player.currentTrack?.id == track.id ? "waveform" : "music.note")
                                            } else {
                                                Text(String(track.trackNumber ?? index + 1)).monospacedDigit()
                                            }
                                            VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
                                                Text(track.title)
                                                if playlist != nil, let artist = track.artist {
                                                    Text(artist).font(.caption).foregroundStyle(.secondary)
                                                }
                                            }
                                            Spacer()
                                            if playlist != nil, player.currentTrack?.id == track.id {
                                                Image(systemName: "waveform")
                                                    .accessibilityLabel("Now Playing")
                                            }
                                            if let duration = track.duration {
                                                Text(MusicPresentation.clockTime(duration)).font(.caption.monospacedDigit())
                                            }
                                        }
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .contentShape(.rect)
                                    }
                                    .contextMenu {
                                        if player.canEditMusicQueue {
                                            if player.currentTrack != nil {
                                                Button("Play Next", systemImage: "text.insert") {
                                                    player.playNext(track)
                                                }
                                            }
                                            Button("Add to Queue", systemImage: "text.append") {
                                                player.addToQueue(track)
                                            }
                                        }
                                        Button("Shuffle from Here", systemImage: "shuffle") {
                                            player.playMusicDetail(selectedTrackID ?? detail.id, tracks: tracks, startingAt: track.id, queueMode: .shuffled)
                                        }
                                    }
                                }
                            }
                        }
                        .padding(PrismediaSpacing.section)
                    }
                    .frame(maxWidth: .infinity)
                    .focusSection()
                }
                .padding(.horizontal, PrismediaLayout.televisionContentInset)
                .padding(.vertical, PrismediaSpacing.extraExtraLarge)
            }
            .task(id: detail.id) {
                parentArtist = nil
                guard detail.kind == .audioLibrary, let parentID = detail.parentEntityID,
                    tracks.first?.artist == nil, let client = environment.client,
                    let artist = try? await client.fetchEntityThumbnails(ids: [parentID]).first,
                    artist.kind == .musicArtist, !Task.isCancelled
                else { return }
                parentArtist = artist.title
            }
            .onPlayPauseCommand {
                if player.isPlaying { player.pause() }
                else if player.currentTrack != nil { player.resume() }
                else { Task { await play(.ordered) } }
            }
            .accessibilityIdentifier("tv.music.detail")
            .environment(\.prismediaPaper, .paper(for: detail.kind))
        }

        private func play(_ mode: MusicQueueStartMode) async {
            guard loading == nil, let client = environment.client else { return }
            loading = mode
            errorMessage = nil
            defer { loading = nil }
            let queueID = player.currentQueueID
            do {
                let songs = isArtist ? try await MusicLibraryQueueLoader(client: client).tracks(forArtist: detail) : tracks
                guard !Task.isCancelled, player.currentQueueID == queueID else { return }
                guard !songs.isEmpty, selectedTrackID == nil || selectedTrack != nil else {
                    errorMessage = "No playable tracks available."
                    return
                }
                player.playMusicDetail(selectedTrackID ?? detail.id, tracks: songs, startingAt: selectedTrackID, queueMode: mode)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
#endif
