#if os(iOS)
    import SwiftUI

    /// The photos of one album.
    struct PhotoAlbumView: View {
        @Environment(\.dismiss) private var dismiss
        @Environment(PrismediaAppEnvironment.self) private var environment
        @State private var album: PhotoAlbum
        @State private var action: PhotoAlbumAction?
        let photos: PhotosDependencies

        init(_ album: PhotoAlbum, photos: PhotosDependencies) {
            _album = State(initialValue: album)
            self.photos = photos
        }

        var body: some View {
            PhotoBrowser(photos: photos, scope: scope, remove: removal) {
                PhotoHeading(title: album.title, facts: facts) {
                    if album.canEdit {
                        Menu("Album", systemImage: "ellipsis.circle") {
                            PhotoAlbumMenuItems(album: album) { action = $0 }
                        }
                        .labelStyle(.iconOnly)
                        .font(.title3)
                        .frame(minWidth: 44, minHeight: 44)
                        .accessibilityIdentifier("photos.album-menu")
                    }
                }
            }
            .navigationTitle(album.title)
            .photoAlbumActions($action, service: photos.service) { isDeleted in
                photos.detail.onEntityMutated()
                if isDeleted { dismiss() }
            }
            .task(id: environment.contentRevision) { await refresh() }
        }

        private var scope: PhotoFilters {
            var scope = PhotoFilters()
            scope.albumID = album.id
            return scope
        }

        private var facts: [String] {
            [
                album.photoCount.formatted(), album.location,
                album.lastBackupAt?.formatted(.relative(presentation: .named)),
            ].compactMap { $0 }
        }

        /// Only photos that were added by hand can be taken out again.
        private var removal: (([UUID]) async throws -> Void)? {
            guard album.canEdit, album.kind == .album else { return nil }
            return { [id = album.id, service = photos.service] in try await service.removePhotos($0, from: id) }
        }

        private func refresh() async {
            // What is shown stays when this fails. The photos report their own errors.
            guard let current = try? await photos.service.album(album.id), !Task.isCancelled else { return }
            album = current
            // Ratings, tags, and new photos change what rules match. The server catches up on its own every hour.
            if album.kind == .smart, album.canEdit, (try? await photos.service.refreshAlbum(album.id)) == true {
                photos.detail.onEntityMutated()
            }
        }
    }

    #if DEBUG
        #Preview("Photo Album") {
            PhotosPreview { PhotoAlbumView(PhotosPreviewLibrary.albums[0], photos: $0) }
        }

        #Preview("Photo Album, Empty") {
            PhotosPreview(.empty) { PhotoAlbumView(PhotosPreviewLibrary.albums[0], photos: $0) }
        }
    #endif
#endif
