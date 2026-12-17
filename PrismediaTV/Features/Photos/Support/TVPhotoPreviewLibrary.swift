#if DEBUG && os(tvOS)
    import Foundation

    struct TVPhotoPreviewLibrary: PhotoTimelineLoading, PhotoAlbumLoading {
        static let dependencies = EntityDetailDependencies(
            detailLoader: PreviewEntityDetailLoader(detail: EntityDetailPreviewFixture.detail),
            mutator: nil, collectionItemsLoader: nil, readerService: nil, videoPlaybackService: nil,
            onEntityMutated: {}
        )

        private let items = EntityImageViewerPreviewData.items
        func albums() async throws -> [PhotoAlbum] {
            [try await album(EntityImageViewerPreviewData.firstID)]
        }

        func album(_ id: UUID) async throws -> PhotoAlbum {
            PhotoAlbum(id: id, title: "Pacific Coast", kind: .album, photoCount: items.count, covers: items)
        }

        func timeline(_ filters: PhotoFilters) async throws -> PhotoTimeline {
            PhotoTimeline(PhotoTimelineResponse(days: [.init(date: .today(), shapes: [125, 150])]))
        }

        func photos(_ filters: PhotoFilters, offset: Int, limit: Int) async throws -> PhotoPage {
            PhotoPage(items: Array(items.dropFirst(offset).prefix(limit)), totalCount: items.count)
        }

        func covers(_ filters: PhotoFilters, days: [LocalDay]) async throws -> [LocalDay: EntityThumbnail] { [:] }
    }
#endif
