#if os(iOS) || os(macOS)
    import SwiftUI

    struct MusicAlbumDetailView: View {
        @Environment(PrismediaAppEnvironment.self) private var environment
        @Environment(MusicPlayerController.self) private var controller
        @State private var artworkPalette: ArtworkPalette?
        @State private var collectionPhase = MusicCollectionPlaybackPhase.loading
        @State private var resolvedParentArtist: String?
        @State private var trackForCollection: MusicTrack?
        @Environment(\.musicPlaylistEditor) private var playlistEditor
        @State private var selectedSection = EntityDetailSectionID.details
        #if os(iOS)
            @Environment(\.horizontalSizeClass) private var horizontalSizeClass
        #endif
        let detail: EntityDetail
        let preview: EntityLinkPreview?
        let selectedTrackID: UUID?
        let collectionLoader: MusicCollectionQueueLoader?
        let sectionSupport: EntityDetailSectionSupport

        init(
            detail: EntityDetail,
            preview: EntityLinkPreview? = nil,
            selectedTrackID: UUID? = nil,
            collectionLoader: MusicCollectionQueueLoader? = nil,
            sectionSupport: EntityDetailSectionSupport = EntityDetailSectionSupport()
        ) {
            self.detail = detail
            self.preview = preview
            self.selectedTrackID = selectedTrackID
            self.collectionLoader = collectionLoader
            self.sectionSupport = sectionSupport
        }

        private var artist: String {
            guard collectionLoader == nil else { return collectionArtist }
            return MusicPresentation.albumArtist(
                detail: detail,
                resolvedParentArtist: resolvedParentArtist
            )
        }

        private var collectionArtist: String {
            let artists = Set(
                tracks.compactMap { track -> String? in
                    let artist = track.artist?.trimmingCharacters(in: .whitespacesAndNewlines)
                    return artist?.isEmpty == false ? artist : nil
                }
            )
            if artists.count == 1, let artist = artists.first { return artist }
            return artists.isEmpty ? "" : "Various Artists"
        }

        private var artworkPath: String? {
            detail.capabilities.compactMap { capability -> EntityImagesCapability? in
                guard case .images(let images) = capability else { return nil }
                return images
            }.first.flatMap { images in
                images.items.first { ["cover", "poster", "thumbnail"].contains($0.kind) }?.path
                    ?? images.coverURL
                    ?? images.thumbnail2xURL
                    ?? images.thumbnailURL
            } ?? (collectionLoader == nil ? nil : preview?.artworkPath ?? tracks.first?.artworkPath)
        }

        private var tracks: [MusicTrack] {
            if collectionLoader != nil {
                guard case .content(let snapshot) = collectionPhase else { return [] }
                return snapshot.playlistTracks
            }
            return MusicEntityProjection.tracks(in: detail, artist: artist)
        }

        private var trackSections: [MusicTrackSection] {
            if collectionLoader != nil, case .content(let snapshot) = collectionPhase {
                return [MusicTrackSection(title: nil, tracks: snapshot.playlistTracks)]
            }
            return MusicTrackSection.sections(for: tracks)
        }

        private var facts: MusicAlbumFacts {
            MusicPresentation.albumFacts(detail: detail, tracks: tracks)
        }

        private var secondaryFacts: String {
            guard collectionLoader != nil else { return facts.secondary }
            switch collectionPhase {
            case .loading:
                return "Loading tracks…"
            case .content(let snapshot):
                let songs = snapshot.playlistTracks
                let count = songs.count == 1 ? "1 song" : "\(songs.count) songs"
                let durations = songs.compactMap(\.duration).filter { $0.isFinite && $0 > 0 }
                guard durations.count == songs.count else { return count }
                return "\(count) · \(MusicPresentation.clockTime(durations.reduce(0, +)))"
            case .empty:
                return "No playable audio"
            case .failure:
                return "Tracks unavailable"
            }
        }

        private var sectionPresentation: EntityDetailPresentation {
            EntityDetailPresentation(
                detail: detail,
                canEditMetadata: sectionSupport.canEditMetadata
            )
        }

        private var sections: [EntityDetailSection] {
            sectionPresentation.sections(
                mainTitle: "Tracks",
                mainSystemImage: "music.note.list"
            )
        }

        var body: some View {
            MusicBrowseBackdrop(
                artworkPath: artworkPath,
                previewPath: preview?.artworkPath,
                fallbackSeed: detail.title,
                systemImage: "music.note",
                palette: $artworkPalette
            ) {
                // Size class picks the page, so it stays put as an iPhone Duo turns
                // or folds; the wide header sets its artwork beside the details only
                // where they fit.
                #if os(macOS)
                    wideContent
                #else
                    if horizontalSizeClass == .regular {
                        wideContent
                    } else {
                        compactContent
                    }
                #endif
            }
            .navigationTitle(selectedTrack?.title ?? detail.title)
            .prismediaInlineNavigationTitle()
            .toolbar {
                if collectionLoader != nil {
                    ToolbarItem(placement: .primaryAction) {
                        playlistActions
                    }
                }
            }
            .sheet(item: $trackForCollection) { track in
                AddToCollectionSheet(
                    items: [CollectionEntityReference(entityType: .audioTrack, entityID: track.id)]
                )
                .environment(environment)
            }
            .onChange(of: playlistEditor?.wrappedValue?.id) { previous, current in
                if previous == detail.id, current == nil {
                    Task { await loadCollectionIfNeeded() }
                }
            }
            .task(id: detail.parentEntityID) { await resolveParentArtist() }
            .task(id: detail.id) { await loadCollectionIfNeeded() }
        }

        private var playlistActions: some View {
            Menu {
                if controller.canEditMusicQueue, !tracks.isEmpty {
                    if controller.currentTrack != nil {
                        Button("Play Next", systemImage: "text.insert") { controller.playNext(tracks) }
                    }
                    Button("Add to Queue", systemImage: "text.append") { controller.addToQueue(tracks) }
                    Divider()
                }
                if case .content(let snapshot) = collectionPhase,
                    MusicPlaylistMutation.canEdit(detail.capability(EntityCollectionConfigurationCapability.self), snapshot: snapshot),
                    environment.client != nil, let playlistEditor
                {
                    Button("Edit Playlist", systemImage: "list.bullet.indent") {
                        playlistEditor.wrappedValue = MusicPlaylistEditRequest(id: detail.id, tracks: tracks)
                    }
                    .accessibilityIdentifier("music.playlist.edit")
                }
                NavigationLink(value: EntityLink(entityID: detail.id, kind: .collection)) {
                    Label("View Collection", systemImage: "rectangle.stack")
                }
            } label: {
                Label("Playlist Actions", systemImage: "music.note.list")
            }
            .accessibilityIdentifier("music.playlist.actions")
        }

        private var compactContent: some View {
            List {
                musicHeader
                    .padding(PrismediaSpacing.large)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)

                EntityDetailSectionPicker(
                    sections: sections,
                    selection: $selectedSection,
                    horizontalPadding: PrismediaSpacing.large
                )

                EntityDetailSectionSwitcher(
                    presentation: sectionPresentation,
                    selection: selectedSection,
                    horizontalPadding: PrismediaSpacing.large,
                    support: sectionSupport
                ) {
                    trackContent
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
        }

        private var wideContent: some View {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: PrismediaSpacing.large) {
                    musicHeader
                        .padding(.horizontal, PrismediaSpacing.extraExtraLarge)
                        .padding(.top, PrismediaSpacing.extraLarge)

                    EntityDetailSectionPicker(
                        sections: sections,
                        selection: $selectedSection,
                        horizontalPadding: PrismediaSpacing.extraExtraLarge
                    )

                    EntityDetailSectionSwitcher(
                        presentation: sectionPresentation,
                        selection: selectedSection,
                        horizontalPadding: PrismediaSpacing.extraExtraLarge,
                        support: sectionSupport
                    ) {
                        trackContent
                            .padding(.horizontal, PrismediaSpacing.extraExtraLarge)
                    }
                }
                .padding(.bottom, PrismediaSpacing.extraExtraLarge)
            }
        }

        private var trackList: some View {
            MusicTrackSectionsView(
                sections: trackSections,
                selectedTrackID: selectedTrackID,
                player: controller,
                showsAlbum: collectionLoader != nil,
                isPlaylist: collectionLoader != nil,
                onPlay: { track in
                    controller.playMusicDetail(selectedTrackID ?? detail.id, tracks: tracks, startingAt: track.id, queueMode: .ordered)
                },
                onShuffle: { track in
                    controller.playMusicDetail(selectedTrackID ?? detail.id, tracks: tracks, startingAt: track.id, queueMode: .shuffled)
                },
                onAddToCollection: addTrackToCollection
            )
        }

        @ViewBuilder
        private var trackContent: some View {
            if collectionLoader == nil {
                if tracks.isEmpty {
                    ContentUnavailableView("No Playable Tracks", systemImage: "music.note")
                        .listRowBackground(Color.clear)
                } else {
                    trackList
                }
            } else {
                switch collectionPhase {
                case .loading:
                    ProgressView("Loading collection audio…")
                        .frame(maxWidth: .infinity, minHeight: 180)
                        .listRowBackground(Color.clear)
                case .content:
                    trackList
                case .empty:
                    ContentUnavailableView(
                        "No Playable Audio",
                        systemImage: "music.note",
                        description: Text("This collection no longer contains playable audio.")
                    )
                    .listRowBackground(Color.clear)
                case .failure(let message):
                    ContentUnavailableView {
                        Label("Couldn’t Load Collection", systemImage: "exclamationmark.triangle")
                    } description: {
                        Text(message)
                    } actions: {
                        Button("Try Again") { Task { await loadCollectionIfNeeded() } }
                    }
                    .listRowBackground(Color.clear)
                }
            }
        }

        private var selectedTrack: MusicTrack? {
            guard let selectedTrackID else { return nil }
            return tracks.first { $0.id == selectedTrackID }
        }

        private var musicHeader: some View {
            let song = selectedTrack
            let albumFacts = collectionLoader != nil
                ? secondaryFacts
                : [facts.primary, secondaryFacts].filter { !$0.isEmpty }.joined(separator: " · ")
            let trackFacts = [song?.album, song?.duration.map(MusicPresentation.clockTime)]
                .compactMap { $0 }.joined(separator: " · ")
            return MusicDetailHeader(
                kind: selectedTrackID != nil ? "Track" : collectionLoader == nil ? "Album" : playlistKind,
                title: song?.title ?? detail.title,
                subtitle: song?.artist ?? artist,
                facts: song == nil ? albumFacts : trackFacts,
                artworkPath: song?.artworkPath ?? artworkPath,
                previewPath: preview?.artworkPath,
                disabled: tracks.isEmpty || (selectedTrackID != nil && song == nil),
                identifier: selectedTrackID != nil ? "music.track" : collectionLoader == nil ? "music.album" : "music.playlist",
                activePlayer: controller.musicDetailID == (selectedTrackID ?? detail.id) ? controller : nil
            ) { mode in
                controller.playMusicDetail(selectedTrackID ?? detail.id, tracks: tracks, startingAt: selectedTrackID, queueMode: mode)
            }
        }

        private var playlistKind: String {
            let mode = detail.capability(EntityCollectionConfigurationCapability.self)?.mode
            if mode == CollectionMode.dynamic.rawValue { return "Smart Playlist" }
            if mode == CollectionMode.hybrid.rawValue { return "Hybrid Playlist" }
            return "Playlist"
        }

        private var addTrackToCollection: ((MusicTrack) -> Void)? {
            { trackForCollection = $0 }
        }

        private func loadCollectionIfNeeded() async {
            guard let collectionLoader else { return }
            collectionPhase = .loading
            do {
                let snapshot = try await collectionLoader.load(collectionID: detail.id)
                guard !Task.isCancelled else { return }
                collectionPhase = snapshot.tracks.isEmpty ? .empty : .content(snapshot)
            } catch is CancellationError {
                return
            } catch {
                guard !Task.isCancelled else { return }
                collectionPhase = .failure(error.localizedDescription)
            }
        }

        private func resolveParentArtist() async {
            guard let parentID = detail.parentEntityID, let client = environment.client else { return }
            guard let parents = try? await client.fetchEntityThumbnails(ids: [parentID]),
                let parent = parents.first
            else { return }
            guard parent.kind == .musicArtist else { return }
            resolvedParentArtist = parent.title
        }

        #if DEBUG
            static let previewDetail: EntityDetail = {
                let json = """
                    {"id":"bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb","kind":"audio-library","title":"1","hasSourceMedia":true,
                    "capabilities":[],"relationships":[{"kind":"music-artist","label":"Artist","entities":[{"id":"cccccccc-cccc-cccc-cccc-cccccccccccc","kind":"music-artist","title":"The Beatles"}]}],
                    "childrenByKind":[{"kind":"audio-track","label":"Tracks","entities":[
                    {"id":"aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1","kind":"audio-track","title":"Let It Be","sortOrder":1,"meta":[{"icon":"duration","label":"4:03"}]},
                    {"id":"aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2","kind":"audio-track","title":"Come Together","sortOrder":2,"meta":[{"icon":"duration","label":"4:19"}]}]}]}
                    """
                return try! PrismediaJSON.decoder().decode(EntityDetail.self, from: Data(json.utf8))
            }()
        #endif
    }

    #if DEBUG
        #Preview("Music Album Detail · Dark") {
            @Previewable @State var controller = MusicPreviewData.controller(playing: false)
            PreviewShell(signedIn: true) {
                NavigationStack { MusicAlbumDetailView(detail: MusicAlbumDetailView.previewDetail) }
                    .environment(controller)
            }
            .preferredColorScheme(.dark)
        }

        #Preview("Music Album Detail · Accessibility") {
            @Previewable @State var controller = MusicPreviewData.controller(playing: false)
            PreviewShell(signedIn: true) {
                NavigationStack { MusicAlbumDetailView(detail: MusicAlbumDetailView.previewDetail) }
                    .environment(controller)
            }
            .environment(\.dynamicTypeSize, .accessibility3)
        }

        #Preview("Music Album Detail · Audio Collection") {
            @Previewable @State var controller = MusicPreviewData.controller(playing: false)
            let preview = MusicCollectionPreviewLoader()

            PreviewShell(signedIn: true) {
                NavigationStack {
                    MusicAlbumDetailView(
                        detail: EntityDetail(
                            id: MusicCollectionPreviewLoader.collection.id,
                            kind: .collection,
                            title: MusicCollectionPreviewLoader.collection.title,
                            parentEntityID: nil,
                            sortOrder: nil,
                            hasSourceMedia: false,
                            capabilities: [],
                            childrenByKind: [],
                            relationships: []
                        ),
                        collectionLoader: MusicCollectionQueueLoader(
                            collectionItemsLoader: preview,
                            detailLoader: preview
                        )
                    )
                }
                .environment(controller)
            }
        }
    #endif
#endif
