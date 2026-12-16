#if os(iOS) || os(macOS)
    import SwiftUI

    struct MusicArtistDetailView: View {
        @Environment(PrismediaAppEnvironment.self) private var environment
        @Environment(MusicPlayerController.self) private var controller
        @State private var artworkPalette: ArtworkPalette?
        @State private var loadingQueueMode: MusicQueueStartMode?
        @State private var playbackError: String?
        @State private var selectedSection = EntityDetailSectionID.details
        let detail: EntityDetail
        let sectionSupport: EntityDetailSectionSupport

        init(
            detail: EntityDetail,
            sectionSupport: EntityDetailSectionSupport = EntityDetailSectionSupport()
        ) {
            self.detail = detail
            self.sectionSupport = sectionSupport
        }

        private var albums: [EntityThumbnail] {
            MusicEntityProjection.artistAlbums(detail)
        }

        private var directTracks: [MusicTrack] {
            MusicEntityProjection.uniqueTracks(MusicEntityProjection.artistTracks(detail))
        }

        private var portraitPath: String? {
            detail.capabilities.compactMap { capability -> EntityImagesCapability? in
                guard case .images(let images) = capability else { return nil }
                return images
            }.first.flatMap { images in
                images.items.first { ["portrait", "profile", "cover", "thumbnail"].contains($0.kind) }?.path
                    ?? images.thumbnail2xURL
                    ?? images.thumbnailURL
                    ?? images.coverURL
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
                mainTitle: "Albums",
                mainSystemImage: "square.stack"
            )
        }

        var body: some View {
            MusicBrowseBackdrop(
                artworkPath: portraitPath ?? albums.first?.bestCoverPath,
                previewPath: nil,
                fallbackSeed: detail.title,
                systemImage: "music.mic",
                palette: $artworkPalette
            ) {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: PrismediaSpacing.extraLarge) {
                        artistHeader
                        EntityDetailSectionPicker(
                            sections: sections,
                            selection: $selectedSection,
                            horizontalPadding: 0
                        )
                        EntityDetailSectionSwitcher(
                            presentation: sectionPresentation,
                            selection: selectedSection,
                            horizontalPadding: 0,
                            support: sectionSupport
                        ) {
                            if !albums.isEmpty {
                                albumGrid
                            }
                            if !directTracks.isEmpty {
                                Text("Tracks").font(.title3.bold())
                                MusicTrackSectionsView(
                                    sections: MusicTrackSection.sections(for: directTracks),
                                    player: controller,
                                    onPlay: { controller.playMusicDetail(detail.id, tracks: directTracks, startingAt: $0.id, queueMode: .ordered) },
                                    onShuffle: { controller.playMusicDetail(detail.id, tracks: directTracks, startingAt: $0.id, queueMode: .shuffled) },
                                    onAddToCollection: nil
                                )
                            } else if albums.isEmpty {
                                ContentUnavailableView("No Music Available", systemImage: "music.note")

                            }
                        }
                    }
                    .padding(PrismediaSpacing.large)
                    .padding(.bottom, PrismediaSpacing.section)
                }
            }
            .navigationTitle(detail.title)
            #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
            #endif
            .alert("Couldn’t Start Playback", isPresented: playbackErrorPresented) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(playbackError ?? "Please try again.")
            }
        }

        private var artistHeader: some View {
            MusicDetailHeader(
                kind: "Artist",
                title: detail.title,
                subtitle: nil,
                facts: albums.count == 1 ? "1 album" : "\(albums.count) albums",
                artworkPath: portraitPath ?? albums.first?.bestCoverPath,
                portrait: true,
                loadingMode: loadingQueueMode,
                disabled: albums.isEmpty && directTracks.isEmpty,
                identifier: "music.artist",
                activePlayer: controller.musicDetailID == detail.id ? controller : nil
            ) { mode in
                Task { await playArtist(queueMode: mode) }
            }
        }

        private var albumGrid: some View {
            EntityThumbnailGrid(items: albums, minimumColumnWidth: 150) { album, layout in
                NavigationLink(value: EntityLink(thumbnail: album, previewSubtitle: detail.title)) {
                    EntityThumbnailCardView(item: album, layout: layout, subtitle: detail.title)
                }
                .buttonStyle(.plain)
                .onAppear { prewarmArtwork(after: album.id) }
            }
        }

        private func prewarmArtwork(after itemID: UUID) {
            guard let client = environment.client else { return }
            let urls =
                EntityGridArtworkPrewarming
                .paths(after: itemID, in: albums)
                .compactMap { client.assetURL(for: $0) }
            guard !urls.isEmpty else { return }
            Task(priority: .utility) { await RemoteArtworkPipeline.shared.prewarm(urls) }
        }

        private func playArtist(queueMode: MusicQueueStartMode) async {
            guard let client = environment.client else { return }
            guard loadingQueueMode == nil else { return }
            loadingQueueMode = queueMode
            defer { loadingQueueMode = nil }
            do {
                let queueID = controller.currentQueueID
                let tracks = try await MusicLibraryQueueLoader(client: client).tracks(forArtist: detail)
                guard !Task.isCancelled, queueID == controller.currentQueueID else { return }
                guard !tracks.isEmpty else {
                    playbackError = "No playable tracks are available for this artist."
                    return
                }
                controller.playMusicDetail(
                    detail.id,
                    tracks: tracks,
                    queueMode: queueMode
                )
            } catch is CancellationError {
                return
            } catch {
                playbackError = error.localizedDescription
            }
        }

        private var playbackErrorPresented: Binding<Bool> {
            Binding(
                get: { playbackError != nil },
                set: { if !$0 { playbackError = nil } }
            )
        }

        #if DEBUG
            fileprivate static let previewDetail: EntityDetail = {
                let json = """
                    {"id":"cccccccc-cccc-cccc-cccc-cccccccccccc","kind":"music-artist","title":"AmaLee","hasSourceMedia":false,"capabilities":[],"relationships":[],
                    "childrenByKind":[{"kind":"audio-library","label":"Albums","entities":[
                    {"id":"bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb1","kind":"audio-library","title":"Rise of the Monarch","meta":[{"icon":"year","label":"2025"}]},
                    {"id":"bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb2","kind":"audio-library","title":"Nostalgia","meta":[{"icon":"year","label":"2024"}]}]}]}
                    """
                return try! PrismediaJSON.decoder().decode(EntityDetail.self, from: Data(json.utf8))
            }()
        #endif
    }

    #if DEBUG
        #Preview("Music Artist Detail · Dark") {
            @Previewable @State var controller = MusicPreviewData.controller(playing: false)
            PreviewShell(signedIn: true) {
                NavigationStack { MusicArtistDetailView(detail: MusicArtistDetailView.previewDetail) }
                    .environment(controller)
            }
            .preferredColorScheme(.dark)
        }

        #Preview("Music Artist Detail · Accessibility") {
            @Previewable @State var controller = MusicPreviewData.controller(playing: false)
            PreviewShell(signedIn: true) {
                NavigationStack { MusicArtistDetailView(detail: MusicArtistDetailView.previewDetail) }
                    .environment(controller)
            }
            .environment(\.dynamicTypeSize, .accessibility3)
        }
    #endif
#endif
