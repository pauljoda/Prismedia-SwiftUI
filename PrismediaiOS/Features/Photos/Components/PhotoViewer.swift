#if os(iOS)
    import SwiftUI

    /// Shows the photos of a timeline one at a time, over the whole screen.
    struct PhotoViewer: View {
        @Environment(\.dismiss) private var dismiss
        @State private var contentLoader: EntityMediaContentLoader
        @State private var position: Int
        @State private var scrolled: Int?
        /// The positions that can be reached by swiping. Moves along when one of its ends comes near.
        @State private var window: Range<Int>
        @State private var showsControls = true
        @State private var showsInfo = false
        @State private var confirmsDeletion = false
        @State private var detail: EntityDetail?
        @State private var metadataLink: EntityLink?
        @State private var errorMessage: String?
        let photos: PhotosDependencies
        let store: PhotoTimelineStore
        /// Called with the position of each photo that is shown.
        let onShow: (Int) -> Void
        /// Called when a photo was changed or deleted.
        let onChange: () -> Void

        private static let reach = 1000

        init(
            photos: PhotosDependencies, store: PhotoTimelineStore, opening position: Int,
            onShow: @escaping (Int) -> Void, onChange: @escaping () -> Void
        ) {
            self.photos = photos
            self.store = store
            self.onShow = onShow
            self.onChange = onChange
            _position = State(initialValue: position)
            _scrolled = State(initialValue: position)
            _window = State(initialValue: Self.window(around: position, of: store.timeline.total))
            _contentLoader = State(
                initialValue: EntityMediaContentLoader(
                    detailLoader: photos.detail.detailLoader,
                    sourceLoader: photos.detail.imageSourceLoader,
                    retainedItems: []))
        }

        var body: some View {
            NavigationStack {
                GeometryReader { geometry in
                    pager(size: geometry.size)
                }
                .ignoresSafeArea()
                .background { Color.black.ignoresSafeArea() }
                .toolbar { controls }
                .toolbarBackground(.hidden, for: .navigationBar, .bottomBar)
                .toolbarVisibility(showsControls ? .visible : .hidden, for: .navigationBar, .bottomBar)
                .statusBarHidden(!showsControls)
                .prismediaEntityDestination(item: $metadataLink, dependencies: photos.detail)
            }
            .suppressesMusicMiniPlayer()
            .onChange(of: scrolled) { if let scrolled { position = scrolled } }
            .onChange(of: position) { onShow(position) }
            .task(id: photo?.id) { await prepare() }
            .sheet(isPresented: $showsInfo) {
                if let photo {
                    PhotoInfoSheet(photo: photo, detail: detail, rate: rate) {
                        metadataLink = EntityLink(thumbnail: photo, intent: .metadata)
                    }
                }
            }
            .alert("Couldn’t Save", isPresented: hasError) {
            } message: {
                Text(errorMessage ?? "")
            }
            .accessibilityAction(.escape) { dismiss() }
        }

        private var photo: EntityThumbnail? { store.photo(at: position) }

        private var hasError: Binding<Bool> {
            Binding { errorMessage != nil } set: { if !$0 { errorMessage = nil } }
        }

        private func pager(size: CGSize) -> some View {
            ScrollView(.horizontal) {
                LazyHStack(spacing: 0) {
                    ForEach(window, id: \.self) { position in
                        page(position)
                            .frame(width: size.width, height: size.height)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollIndicators(.hidden)
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $scrolled)
            .onScrollPhaseChange { _, phase in
                if phase == .idle { followPosition() }
            }
            .onChange(of: store.timeline.total) { window = Self.window(around: position, of: store.timeline.total) }
        }

        @ViewBuilder
        private func page(_ position: Int) -> some View {
            if let photo = store.photo(at: position) {
                PhotoViewerPage(
                    photo: photo,
                    contentLoader: contentLoader,
                    isActive: position == self.position,
                    showsControls: showsControls
                ) {
                    withAnimation(.easeOut(duration: 0.2)) { showsControls.toggle() }
                }
                .id(photo.id)
            } else {
                ProgressView().tint(PrismediaColor.onMedia)
            }
        }

        @ToolbarContentBuilder
        private var controls: some ToolbarContent {
            ToolbarItem(placement: .cancellationAction) {
                PrismediaToolbarActionButton("Close", systemImage: "xmark") { dismiss() }
                    .accessibilityIdentifier("photo-viewer.close")
            }
            ToolbarItem(placement: .principal) {
                VStack(spacing: 0) {
                    Text(PhotoDateText.day(store.day(at: position)?.date, isShort: true))
                        .font(.subheadline.weight(.semibold))
                    if let caption { Text(caption).font(.caption).foregroundStyle(.secondary) }
                }
                .lineLimit(1)
                .accessibilityElement(children: .combine)
            }
            ToolbarItem(placement: .primaryAction) {
                PrismediaToolbarActionButton("Info", systemImage: "info.circle") { showsInfo = true }
                    .accessibilityIdentifier("photo-viewer.info")
            }
            if let photo {
                ToolbarItemGroup(placement: .bottomBar) {
                    Button(
                        photo.isFavorite ? "Remove from Favorites" : "Add to Favorites",
                        systemImage: photo.isFavorite ? "heart.fill" : "heart"
                    ) { toggleFavorite(photo) }
                    PhotoRatingMenu(rating: photo.rating, rate: rate)
                    PhotoShareButton(photos: [photo], service: photos.service)
                    if photos.isAdministrator {
                        Button("Delete", systemImage: "trash") { confirmsDeletion = true }
                            .confirmationDialog(
                                "Delete this photo?", isPresented: $confirmsDeletion, titleVisibility: .visible
                            ) {
                                Button("Delete Photo", role: .destructive) { delete(photo) }
                            } message: {
                                Text("Its file is deleted from the server. This cannot be undone.")
                            }
                    }
                }
            }
        }

        /// The time and place of the photo, once known.
        private var caption: String? {
            guard let detail, detail.id == photo?.id, let facts = detail.capability(EntityPhotoMetadataCapability.self)
            else { return nil }
            return [facts.takenAt?.formatted(date: .omitted), facts.placeName]
                .compactMap { $0 }.joined(separator: " · ").nilIfEmpty
        }

        private func prepare() async {
            let position = position
            await store.loadPhotos(at: max(0, position - 30)..<position + 31)
            guard let photo = store.photo(at: position) else { return }
            let near = [position, position + 1, position - 1].compactMap(store.photo)
            if let loaded = try? await contentLoader.loadDetail(id: photo.id), !Task.isCancelled { detail = loaded }
            await contentLoader.prepare(activeEntityID: photo.id, sequence: EntityMediaSequence(items: near))
        }

        private func followPosition() {
            let isNearEnd =
                (position - window.lowerBound < 20 && window.lowerBound > 0)
                || (window.upperBound - position < 20 && window.upperBound < store.timeline.total)
            if isNearEnd { window = Self.window(around: position, of: store.timeline.total) }
        }

        private static func window(around position: Int, of total: Int) -> Range<Int> {
            max(0, position - reach)..<max(0, min(total, position + reach))
        }

        private func rate(_ rating: Int?) {
            guard let photo else { return }
            change(photo, \.rating, to: rating) { try await photos.service.rate([photo.id], rating) }
        }

        private func toggleFavorite(_ photo: EntityThumbnail) {
            let isFavorite = !photo.isFavorite
            change(photo, \.isFavorite, to: isFavorite) {
                try await photos.service.setFavorite(isFavorite, photoID: photo.id)
            }
        }

        /// Shows a change at once and takes it back if it could not be saved.
        private func change<Value>(
            _ photo: EntityThumbnail, _ field: WritableKeyPath<EntityThumbnail, Value>, to value: Value,
            save: @escaping () async throws -> Void
        ) {
            store.update(photo.id) { $0[keyPath: field] = value }
            Task {
                do {
                    try await save()
                    onChange()
                } catch {
                    store.update(photo.id) { $0[keyPath: field] = photo[keyPath: field] }
                    errorMessage = error.localizedDescription
                }
            }
        }

        private func delete(_ photo: EntityThumbnail) {
            Task {
                do {
                    try await photos.service.deletePhoto(photo.id)
                    onChange()
                    // The next photo moves into this position.
                    await store.reload()
                    if store.timeline.total == 0 { dismiss() }
                    scrolled = min(position, max(0, store.timeline.total - 1))
                } catch {
                    errorMessage = error.localizedDescription
                }
            }
        }
    }
#endif
