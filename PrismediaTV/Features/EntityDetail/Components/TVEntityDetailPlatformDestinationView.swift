#if os(tvOS)
    import SwiftUI

    struct EntityDetailPlatformDestinationView<StandardContent: View>: View {
        let detail: EntityDetail
        let link: EntityLink
        let dependencies: EntityDetailDependencies
        let imageViewerSession: EntityImageViewerSession?
        let onAcquisitionMutated: @MainActor () async -> Void
        let onEntityPruned: @MainActor () -> Void
        @ViewBuilder let standardContent: (EntityDetail) -> StandardContent

        var body: some View {
            switch EntityDestinationPolicy.style(
                for: detail.kind,
                on: .current,
                intent: link.intent
            ) {
            case .nativeAudioCollection:
                if let items = dependencies.collectionItemsLoader {
                    TVMusicPlaylistView(
                        detail: detail,
                        loader: MusicCollectionQueueLoader(
                            collectionItemsLoader: items,
                            detailLoader: dependencies.detailLoader
                        )
                    )
                } else {
                    standardContent(detail)
                }
            case .standard where detail.kind == .audioTrack:
                MusicTrackDestination(detail: detail, loader: dependencies.detailLoader) { album, trackID in
                    TVMusicDetailView(detail: album, selectedTrackID: trackID)
                }
            case .standard where detail.kind == .musicArtist || detail.kind == .audioLibrary:
                TVMusicDetailView(
                    detail: detail,
                    selectedTrackID: link.sourceThumbnail.flatMap { $0.kind == .audioTrack ? $0.id : nil }
                )
            case .televisionSeasons:
                TVSeasonsDetailView(
                    rootDetail: detail,
                    routeLink: link,
                    dependencies: dependencies
                )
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
            default:
                standardContent(detail)
            }
        }
    }

    #if DEBUG
        #Preview("TV Entity Detail Destination") {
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
                standardContent: {
                    Text($0.title).padding(PrismediaLayout.televisionContentInset)
                }
            )
        }
    #endif
#endif
