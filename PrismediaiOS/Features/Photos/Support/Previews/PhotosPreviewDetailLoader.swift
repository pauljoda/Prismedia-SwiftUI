#if DEBUG
    import Foundation

    /// Details and files of the photos in previews.
    struct PhotosPreviewDetailLoader: EntityDetailLoading, EntityImageSourceLoading {
        func loadEntity(id: UUID) async throws -> EntityDetail {
            try PhotosPreviewLibrary.detail(of: photo(id))
        }

        func loadEntitySourceData(id: UUID) async throws -> Data {
            guard let path = try photo(id).coverURL, let url = URL(string: path) else {
                throw URLError(.fileDoesNotExist)
            }
            return try await PhotosPreviewArtwork().data(for: url)
        }

        private func photo(_ id: UUID) throws -> EntityThumbnail {
            guard let photo = PhotosPreviewLibrary.photos.first(where: { $0.id == id }) else {
                throw URLError(.fileDoesNotExist)
            }
            return photo
        }
    }
#endif
