#if os(iOS)
    import SwiftUI

    /// The photos that have every one of some tags, or none at all.
    struct PhotoTagView: View {
        @Environment(\.dismiss) private var dismiss
        @Environment(PrismediaAppEnvironment.self) private var environment
        @Environment(PrismediaAppRouter.self) private var router
        @State private var chosen: [PhotoTag]
        @State private var matching: PhotoTagSummary?
        @State private var isNaming = false
        let photos: PhotosDependencies

        /// Most suggestions for narrowing the photos further.
        private static let relatedLimit = 12

        /// - Parameter tag: The tag to start from, or nil for photos without tags.
        init(_ tag: PhotoTag?, photos: PhotosDependencies) {
            _chosen = State(initialValue: tag.map { [$0] } ?? [])
            self.photos = photos
        }

        var body: some View {
            PhotoBrowser(photos: photos, scope: scope) {
                PhotoHeading(title: title, facts: [matching?.totalCount.formatted()].compactMap { $0 }) {
                    if !chosen.isEmpty {
                        Button("Save as Smart Album", systemImage: "rectangle.stack.badge.plus") { isNaming = true }
                            .labelStyle(.iconOnly)
                            .font(.title3)
                            .frame(minWidth: 44, minHeight: 44)
                            .accessibilityIdentifier("photos.save-smart-album")
                    }
                }
                if !chosen.isEmpty { PhotoTagChoice(chosen: chosen, related: related, toggle: toggle) }
            }
            .navigationTitle(title)
            .task(id: "\(scope) \(environment.contentRevision) \(environment.allowsNsfwContent)") {
                let loaded = try? await photos.service.tags(scope)
                if let loaded, !Task.isCancelled { matching = loaded }
            }
            .photoAlbumName("New Smart Album", suggestion: title, isPresented: $isNaming) { name in
                let rules = PhotoRuleGroup(tags: chosen.map(\.name))
                let id = try await photos.service.save(PhotoAlbumDraft(title: name, rules: rules))
                photos.detail.onEntityMutated()
                router.open(page: PhotosRoute.album(try await photos.service.album(id)))
            }
        }

        private var title: String {
            chosen.isEmpty ? String(localized: "Untagged") : chosen.map(\.name).joined(separator: ", ")
        }

        private var scope: PhotoFilters {
            var scope = PhotoFilters()
            scope.tagIDs = Set(chosen.map(\.id))
            scope.isUntagged = chosen.isEmpty
            return scope
        }

        /// A tag that every photo has would not narrow anything.
        private var related: [PhotoTag] {
            guard let matching else { return [] }
            return Array(
                matching.tags.filter { tag in
                    tag.count < matching.totalCount && !chosen.contains { $0.id == tag.id }
                }.prefix(Self.relatedLimit))
        }

        private func toggle(_ tag: PhotoTag) {
            if chosen.contains(where: { $0.id == tag.id }) {
                if chosen.count == 1 { return dismiss() }
                chosen.removeAll { $0.id == tag.id }
            } else {
                chosen.append(tag)
            }
        }
    }

    #if DEBUG
        #Preview("Photo Tag") {
            PhotosPreview { PhotoTagView(PhotosPreviewLibrary.tags[0], photos: $0) }
        }
    #endif
#endif
