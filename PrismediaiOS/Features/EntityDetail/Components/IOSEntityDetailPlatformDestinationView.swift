#if os(iOS)
import SwiftUI

struct EntityDetailPlatformDestinationView<StandardContent: View>: View {
    let detail: EntityDetail
    let link: EntityLink
    let dependencies: EntityDetailDependencies
    let imageViewerSession: EntityImageViewerSession?
    let onAcquisitionMutated: @MainActor () async -> Void
    let onEntityPruned: @MainActor () -> Void
    let onEnterReleaseDate: @MainActor @Sendable () -> Void
    @ViewBuilder let standardContent: (EntityDetail) -> StandardContent

    var body: some View {
        switch EntityDestinationPolicy.style(
            for: detail.kind,
            on: .current,
            intent: link.intent
        ) {
        case .nativeAlbum:
            MusicAlbumDetailView(
                detail: detail,
                preview: link.thumbnailPreview,
                selectedTrackID: link.sourceThumbnail.flatMap { $0.kind == .audioTrack ? $0.id : nil },
                sectionSupport: sectionSupport
            )
        case .nativeArtist:
            MusicArtistDetailView(
                detail: detail,
                sectionSupport: sectionSupport
            )
        case .nativeAudioCollection:
            if let collectionItemsLoader = dependencies.collectionItemsLoader {
                MusicAlbumDetailView(
                    detail: detail,
                    preview: link.thumbnailPreview,
                    collectionLoader: MusicCollectionQueueLoader(
                        collectionItemsLoader: collectionItemsLoader,
                        detailLoader: dependencies.detailLoader
                    ),
                    sectionSupport: sectionSupport
                )
            } else {
                standardContent(detail)
            }
        case .nativeImageViewer:
            if let imageViewerSession {
                EntityImageViewerView(
                    session: imageViewerSession,
                    initialDetail: detail,
                    dependencies: dependencies
                )
            } else {
                standardContent(detail)
            }
        case .standard where detail.kind == .audioTrack:
            MusicTrackDestination(detail: detail, loader: dependencies.detailLoader) { album, trackID in
                MusicAlbumDetailView(
                    detail: album,
                    preview: link.thumbnailPreview,
                    selectedTrackID: trackID,
                    sectionSupport: sectionSupport
                )
            }
        default:
            standardContent(detail)
        }
    }

    private var sectionSupport: EntityDetailSectionSupport {
        EntityDetailSectionSupport(
            ownerLink: link,
            dependencies: dependencies,
            onAcquisitionMutated: onAcquisitionMutated,
            onEntityPruned: onEntityPruned,
            onEnterReleaseDate: onEnterReleaseDate
        )
    }
}

#if DEBUG
    #Preview("iOS Entity Detail Destination") {
        let detail = EntityDetailPreviewFixture.detail
        let dependencies = EntityDetailDependencies(
            detailLoader: PreviewEntityDetailLoader(detail: detail),
            mutator: nil,
            collectionItemsLoader: nil,
            readerService: nil,
            videoPlaybackService: nil,
            onEntityMutated: {}
        )
        EntityDetailPlatformDestinationView(
            detail: detail,
            link: EntityLink(entityID: detail.id, kind: detail.kind),
            dependencies: dependencies,
            imageViewerSession: nil,
            onAcquisitionMutated: {},
            onEntityPruned: {},
            onEnterReleaseDate: {},
            standardContent: { Text($0.title).padding() }
        )
    }
#endif
#endif
