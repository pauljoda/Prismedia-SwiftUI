#if os(iOS)
    import SwiftUI

    /// Every tag that photos have, with the newest photos of each.
    struct PhotoTagsView: View {
        private struct Request: Hashable {
            let contentRevision: Int
            let allowsNsfwContent: Bool
        }

        @Environment(PrismediaAppEnvironment.self) private var environment
        @Environment(PrismediaAppRouter.self) private var router
        @Environment(PhotosPresenter.self) private var presenter
        @State private var summary: PhotoTagSummary?
        @State private var errorMessage: String?
        @State private var query = ""
        let photos: PhotosDependencies

        var body: some View {
            content
                .suppressesMusicMiniPlayerWhileSearching()
                .prismediaScreenBackground()
                .navigationTitle("Tags")
                .searchable(
                    text: $query, placement: .navigationBarDrawer(displayMode: .automatic), prompt: "Find a Tag"
                )
                .laysOutTopSearchField()
                .task(
                    id: Request(
                        contentRevision: environment.contentRevision, allowsNsfwContent: environment.allowsNsfwContent)
                ) { await load() }
        }

        @ViewBuilder
        private var content: some View {
            if let summary {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: PrismediaSpacing.large) {
                        if summary.untaggedCount > 0, text.isEmpty {
                            shelf(String(localized: "Untagged"), summary.untaggedCount, nil)
                        }
                        ForEach(shown) { tag in shelf(tag.name, tag.count, tag) }
                    }
                    .padding(.vertical, PrismediaSpacing.small)
                }
                .overlay {
                    if !text.isEmpty, shown.isEmpty {
                        ContentUnavailableView.search(text: text)
                    } else if summary.totalCount == 0 {
                        ContentUnavailableView("No Photos", systemImage: "photo.on.rectangle.angled")
                    }
                }
                .refreshable { await load() }
                .accessibilityIdentifier("photos.tags")
            } else if let errorMessage {
                PrismediaRetryView(title: String(localized: "Couldn’t Load Tags"), message: errorMessage) {
                    Task { await load() }
                }
                .padding(PrismediaSpacing.extraLarge)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                PrismediaLoadingView("Loading Tags")
            }
        }

        private var text: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

        private var shown: [PhotoTag] {
            (summary?.tags ?? []).filter { text.isEmpty || $0.name.localizedStandardContains(text) }
        }

        /// - Parameter tag: Nil for photos without tags.
        private func shelf(_ title: String, _ count: Int, _ tag: PhotoTag?) -> some View {
            PhotoTagShelf(title: title, count: count, filters: filters(tag), service: photos.service) {
                router.open(page: PhotosRoute.tag(tag))
            } openPhoto: { position in
                open(position, of: tag)
            }
        }

        private func filters(_ tag: PhotoTag?) -> PhotoFilters {
            var filters = PhotoFilters()
            if let tag { filters.tagIDs = [tag.id] } else { filters.isUntagged = true }
            return filters
        }

        private func load() async {
            do {
                let loaded = try await photos.service.tags(PhotoFilters())
                guard !Task.isCancelled else { return }
                summary = loaded
                errorMessage = nil
            } catch {
                if !Task.isCancelled { errorMessage = error.localizedDescription }
            }
        }

        private func open(_ position: Int, of tag: PhotoTag?) {
            Task {
                let store = PhotoTimelineStore(service: photos.service)
                await store.load(filters(tag))
                await store.loadPhotos(at: position..<position + 1)
                presenter.open(position, of: store, photos: photos)
            }
        }
    }

    #if DEBUG
        #Preview("Photo Tags") {
            PhotosPreview { PhotoTagsView(photos: $0) }
        }

        #Preview("Photo Tags, Empty") {
            PhotosPreview(.empty) { PhotoTagsView(photos: $0) }
        }

        #Preview("Photo Tags, Error") {
            PhotosPreview(.failure) { PhotoTagsView(photos: $0) }
        }

        #Preview("Photo Tags, Loading") {
            PhotosPreview(.loading) { PhotoTagsView(photos: $0) }
        }
    #endif
#endif
