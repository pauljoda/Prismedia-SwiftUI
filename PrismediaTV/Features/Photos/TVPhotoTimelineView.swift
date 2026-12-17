#if os(tvOS)
    import SwiftUI

    /// Day shelves share the phone's paged timeline, including the album and visibility filters.
    struct TVPhotoTimelineView: View {
        @Environment(PrismediaAppEnvironment.self) private var environment
        @State private var store: PhotoTimelineStore
        @State private var presentation: TVPhotoPresentation?
        private let dependencies: EntityDetailDependencies
        private let album: PhotoAlbum?

        init(service: any PhotoTimelineLoading, dependencies: EntityDetailDependencies, album: PhotoAlbum? = nil) {
            _store = State(initialValue: PhotoTimelineStore(service: service))
            self.dependencies = dependencies
            self.album = album
        }

        var body: some View {
            Group {
                switch store.phase {
                case .loading:
                    ProgressView("Loading Photos")
                case .failed(let message):
                    unavailable(message)
                case .unsupported:
                    unavailable("Update your Prismedia server to browse photos.")
                case .ready where store.timeline.total == 0:
                    ContentUnavailableView("No Photos", systemImage: "photo.on.rectangle")
                case .ready:
                    shelves
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .task(id: environment.contentRevision) {
                if presentation == nil { await store.load(PhotoFilters(albumID: album?.id)) }
            }
            .fullScreenCover(item: $presentation, onDismiss: {
                store.viewedPosition = nil
                if store.isOutdated { Task { await store.reload() } }
            }) { start in
                TVPhotoViewer(store: store, start: start, dependencies: dependencies)
            }
        }

        private var shelves: some View {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: PrismediaSpacing.section) {
                    HStack(spacing: PrismediaSpacing.extraLarge) {
                        Text(album?.title ?? "Photos").font(.title.bold())
                        Text(store.timeline.total, format: .number)
                            .font(.headline.monospacedDigit())
                            .foregroundStyle(PrismediaColor.textSecondary)
                        Spacer()
                        if store.timeline.total > 1 {
                            PrismediaButton("Slideshow", systemImage: "play.fill") {
                                presentation = TVPhotoPresentation(position: 0, autoplay: true)
                            }
                            .accessibilityIdentifier("tv.photos.slideshow")
                        }
                    }
                    .padding(.horizontal, PrismediaLayout.televisionContentInset)
                    if let error = store.photoError { unavailable(error) }
                    ForEach(store.timeline.days, id: \.start) { day in
                        TVPhotoDayShelf(day: day, store: store) { position in
                            presentation = TVPhotoPresentation(position: position, autoplay: false)
                        }
                    }
                }
                .padding(.vertical, PrismediaSpacing.extraLarge)
            }
        }

        private func unavailable(_ message: String) -> some View {
            ContentUnavailableView {
                Label("Couldn’t Load Photos", systemImage: "photo")
            } description: {
                Text(message)
            } actions: {
                PrismediaButton("Try Again") { Task { await store.reload() } }
            }
        }
    }

    #if DEBUG
        #Preview("Photo timeline") {
            TVPhotoTimelineView(service: TVPhotoPreviewLibrary(), dependencies: TVPhotoPreviewLibrary.dependencies)
                .environment(PrismediaPreviewData.model(signedIn: true))
        }
    #endif
#endif
