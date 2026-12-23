#if os(iOS)
    import SwiftUI

    /// Every album, the trips that could become one, and the devices that back photos up.
    struct PhotoAlbumsView: View {
        private struct Request: Hashable {
            let contentRevision: Int
            let allowsNsfwContent: Bool
        }

        @Environment(PrismediaAppEnvironment.self) private var environment
        @Environment(PrismediaAppRouter.self) private var router
        @Environment(PhotosPresenter.self) private var presenter
        @State private var search: PhotoAlbumSearch
        @ScaledMetric(relativeTo: .subheadline) private var cardWidth: CGFloat = 158
        @State private var albums: [PhotoAlbum]?
        /// Trips that have no album yet, newest first.
        @State private var trips: [PhotoTrip] = []
        @State private var errorMessage: String?
        /// The trip whose album is being named.
        @State private var namedTrip: PhotoTrip?
        @State private var isNaming = false
        @State private var action: PhotoAlbumAction?
        @State private var newPhotoCount: Int?
        let photos: PhotosDependencies

        init(photos: PhotosDependencies) {
            self.photos = photos
            _search = State(initialValue: photos.continuity.state(of: PhotosDestination.albums) ?? PhotoAlbumSearch())
        }

        var body: some View {
            content
                .carried(search, as: PhotosDestination.albums, in: photos)
                .suppressesMusicMiniPlayerWhileSearching()
                .prismediaScreenBackground()
                .searchable(
                    text: $search.query, placement: .navigationBarDrawer(displayMode: .always),
                    prompt: "Find albums, trips or phones"
                )
                .laysOutTopSearchField()
                .navigationTitle("Albums")
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        Menu("New Album", systemImage: "plus") {
                            Button("New Album", systemImage: "rectangle.stack") { name(nil) }
                            Button("New Smart Album", systemImage: "gearshape") { makeSmartAlbum() }
                        }
                        .accessibilityIdentifier("photos.new-album")
                    }
                }
                .task(
                    id: Request(
                        contentRevision: environment.contentRevision, allowsNsfwContent: environment.allowsNsfwContent)
                ) {
                    if photos.isAdministrator {
                        let trashed = PhotoTrash.of(photos.userID).photoIDs
                        newPhotoCount = try? await photos.service.reviewCounts(excluding: trashed)[.new]
                    }
                    await load()
                }
                .photoName("New Album", suggestion: namedTrip?.name ?? "", isPresented: $isNaming, save: create)
                .photoAlbumActions($action, service: photos.service) { _ in photos.detail.onEntityMutated() }
        }

        @ViewBuilder
        private var content: some View {
            if let albums {
                let shown = search.albums(in: albums)
                let suggested = search.trips(in: trips)
                ScrollView {
                    VStack(alignment: .leading, spacing: PrismediaSpacing.section) {
                        if let errorMessage { Text(errorMessage).foregroundStyle(PrismediaColor.destructive) }
                        // The tab bar has no room for Review, which has a place of its own beside wider pages.
                        if photos.isAdministrator, photos.isCompact, search.text.isEmpty { review }
                        if !suggested.isEmpty {
                            PhotoTripShelf(
                                trips: suggested, open: { router.open(page: PhotosRoute.trip($0)) }, makeAlbum: name,
                                dismiss: dismiss, rename: rename)
                        }
                        section("Albums", shown.filter { $0.kind == .album })
                        section("Smart Albums", shown.filter { $0.kind == .smart })
                        devices(shown.filter { $0.kind == .device })
                    }
                    .padding(.vertical, PrismediaSpacing.medium)
                }
                .overlay {
                    if !search.text.isEmpty, shown.isEmpty, suggested.isEmpty {
                        ContentUnavailableView.search(text: search.text)
                    } else if albums.isEmpty, trips.isEmpty {
                        ContentUnavailableView("No Albums", systemImage: "rectangle.stack")
                    }
                }
                .refreshable { await load() }
                .accessibilityIdentifier("photos.albums")
            } else if let errorMessage {
                PrismediaRetryView(title: String(localized: "Couldn’t Load Albums"), message: errorMessage) {
                    Task { await load() }
                }
                .padding(PrismediaSpacing.extraLarge)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                PrismediaLoadingView("Loading Albums")
            }
        }

        private func makeSmartAlbum() {
            presenter.showSheet(
                PhotoAlbumRulesSheet(albumID: nil, service: photos.service) { id in
                    photos.detail.onEntityMutated()
                    Task {
                        if let album = try? await photos.service.album(id) { open(album) }
                    }
                })
        }

        private var review: some View {
            Button {
                router.open(page: PhotosRoute.review)
            } label: {
                HStack {
                    Label("Review", systemImage: "checkmark.rectangle.stack").font(.headline)
                    Spacer()
                    if let newPhotoCount, newPhotoCount > 0 {
                        Text("\(newPhotoCount) New")
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(PrismediaColor.textSecondary)
                    }
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(PrismediaColor.textMuted)
                        .accessibilityHidden(true)
                }
                .padding(PrismediaSpacing.large)
                .background(PrismediaColor.groupedContentBackground, in: .rect(cornerRadius: PrismediaRadius.card))
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .padding(.horizontal, PrismediaSpacing.large)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("photos.albums.review")
        }

        private func heading(_ title: LocalizedStringKey, count: Int) -> some View {
            HStack(alignment: .firstTextBaseline, spacing: PrismediaSpacing.small) {
                Text(title).font(.title3.weight(.semibold))
                Text(count, format: .number)
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(PrismediaColor.textSecondary)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
        }

        @ViewBuilder
        private func section(_ title: LocalizedStringKey, _ albums: [PhotoAlbum]) -> some View {
            if !albums.isEmpty {
                VStack(alignment: .leading, spacing: PrismediaSpacing.medium) {
                    heading(title, count: albums.count)
                    LazyVGrid(
                        columns: [
                            GridItem(
                                .adaptive(minimum: cardWidth), spacing: PrismediaSpacing.large,
                                alignment: .topLeading)
                        ],
                        spacing: PrismediaSpacing.extraLarge
                    ) {
                        ForEach(albums) { album in
                            Button {
                                open(album)
                            } label: {
                                PhotoAlbumCard(album: album)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("photos.album.\(album.id.uuidString)")
                            .contextMenu { if album.canEdit { PhotoAlbumMenuItems(album: album) { action = $0 } } }
                        }
                    }
                }
                .padding(.horizontal, PrismediaSpacing.large)
            }
        }

        @ViewBuilder
        private func devices(_ devices: [PhotoAlbum]) -> some View {
            if !devices.isEmpty {
                VStack(alignment: .leading, spacing: PrismediaSpacing.medium) {
                    heading("Phones", count: devices.count)
                    ForEach(devices) { device in
                        Button {
                            open(device)
                        } label: {
                            PhotoDeviceRow(device: device)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, PrismediaSpacing.large)
            }
        }

        private func open(_ album: PhotoAlbum) { router.open(page: PhotosRoute.album(album)) }

        // MARK: - Loading

        private func load() async {
            do {
                async let found = photos.service.trips()
                var loaded = try await photos.service.albums()
                let trips = try await found.filter { $0.albumId == nil && !$0.isDismissed }
                guard !Task.isCancelled else { return }
                albums = loaded
                self.trips = trips
                errorMessage = nil
                // Ratings, tags, and new photos change what rules match. One at a time, to leave the server room.
                var hasChanged = false
                for album in loaded where album.kind == .smart && album.canEdit {
                    if try await photos.service.refreshAlbum(album.id) { hasChanged = true }
                }
                if hasChanged {
                    loaded = try await photos.service.albums()
                    if !Task.isCancelled { albums = loaded }
                }
            } catch {
                if !Task.isCancelled { errorMessage = error.localizedDescription }
            }
        }

        // MARK: - Changes

        private func name(_ trip: PhotoTrip?) {
            namedTrip = trip
            isNaming = true
        }

        private func create(named name: String) async throws {
            let id =
                if let trip = namedTrip {
                    try await photos.service.createAlbum(from: trip, named: name)
                } else {
                    try await photos.service.createAlbum(named: name)
                }
            photos.detail.onEntityMutated()
            open(try await photos.service.album(id))
        }

        private func rename(_ trip: PhotoTrip, to name: String?) async throws {
            try await photos.service.rename(trip, to: name)
            photos.detail.onEntityMutated()
        }

        private func dismiss(_ trip: PhotoTrip) {
            Task {
                do {
                    try await photos.service.setDismissed(true, trip: trip)
                    withAnimation { trips.removeAll { $0.id == trip.id } }
                } catch {
                    errorMessage = error.localizedDescription
                }
            }
        }
    }

    #if DEBUG
        #Preview("Photo Albums") {
            PhotosPreview { PhotoAlbumsView(photos: $0) }
        }

        #Preview("Photo Albums, Empty") {
            PhotosPreview(.empty) { PhotoAlbumsView(photos: $0) }
        }

        #Preview("Photo Albums, Error") {
            PhotosPreview(.failure) { PhotoAlbumsView(photos: $0) }
        }

        #Preview("Photo Albums, Loading") {
            PhotosPreview(.loading) { PhotoAlbumsView(photos: $0) }
        }
    #endif
#endif
