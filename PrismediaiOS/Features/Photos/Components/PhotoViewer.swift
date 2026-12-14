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
        @State private var action: PhotoAction?
        /// Raised when the details of a photo have to be read again.
        @State private var detailRevision = 0
        @State private var detail: EntityDetail?
        @State private var metadataLink: EntityLink?
        @State private var errorMessage: String?
        let photos: PhotosDependencies
        let store: PhotoTimelineStore
        /// Called when a photo was changed or deleted.
        let onChange: () -> Void

        private static let reach = 1000

        init(
            photos: PhotosDependencies, store: PhotoTimelineStore, opening position: Int,
            onChange: @escaping () -> Void
        ) {
            self.photos = photos
            self.store = store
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
                PhotoPager(positions: window, position: $scrolled, onSettle: followPosition) { page($0) }
                    .onChange(of: store.timeline.total) {
                        window = Self.window(around: position, of: store.timeline.total)
                    }
                    .toolbar { controls }
                    .toolbarBackground(.hidden, for: .navigationBar, .bottomBar)
                    .toolbarVisibility(showsControls ? .visible : .hidden, for: .navigationBar, .bottomBar)
                    .statusBarHidden(!showsControls)
                    .prismediaEntityDestination(item: $metadataLink, dependencies: photos.detail)
            }
            .suppressesMusicMiniPlayer()
            .onChange(of: scrolled) { if let scrolled { position = scrolled } }
            .onChange(of: position) { store.viewedPosition = position }
            .task(id: "\(photo?.id.uuidString ?? "") \(detailRevision)") { await prepare() }
            .photoActions($action, photos: photos, onFinish: finish)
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
            Binding {
                errorMessage != nil
            } set: {
                if !$0 { errorMessage = nil }
            }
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
                PhotoViewerTitle(
                    title: PhotoDateText.day(store.day(at: position)?.date, isShort: true), caption: caption)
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
                    Menu("More", systemImage: "ellipsis") {
                        Button("Edit", systemImage: "slider.horizontal.3") { action = .edit([photo]) }
                        Button("Add to Album", systemImage: "rectangle.stack.badge.plus") {
                            action = .addToAlbum([photo])
                        }
                    }
                    if photos.isAdministrator {
                        Button("Delete", systemImage: "trash") { action = .delete([photo]) }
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
                try await photos.service.setFavorite(isFavorite, photoIDs: [photo.id])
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

        private func finish(_ result: PhotoActionResult) {
            onChange()
            guard let photo else { return }
            Task {
                switch result {
                case .edited:
                    // A photo with another date moves once the viewer closes.
                    await contentLoader.forgetDetail(id: photo.id)
                    await store.refreshPhotos([photo.id])
                    detailRevision += 1
                case .addedToAlbum:
                    break
                case .deleted:
                    // The next photo moves into this position.
                    await store.reload()
                    if store.timeline.total == 0 { dismiss() }
                    scrolled = min(position, max(0, store.timeline.total - 1))
                }
            }
        }
    }

    #if DEBUG
        #Preview("Photo Viewer") {
            @Previewable @State var store = PhotoTimelineStore(service: PhotosPreviewService())
            PhotosPreview { photos in
                if store.phase == .ready { PhotoViewer(photos: photos, store: store, opening: 3) {} }
            }
            .task { await store.load(PhotoFilters()) }
        }
    #endif
#endif
