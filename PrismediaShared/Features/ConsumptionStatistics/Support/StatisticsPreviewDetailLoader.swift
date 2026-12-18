import SwiftUI

#if DEBUG
    struct StatisticsPreviewDetailLoader: EntityDetailLoading {
        func loadEntity(id: UUID) async throws -> EntityDetail {
            throw URLError(.resourceUnavailable)
        }
    }

#endif

#if DEBUG
    extension EntityDetailDependencies {
        static var statisticsPreview: Self {
            Self(
                detailLoader: StatisticsPreviewDetailLoader(), mutator: nil,
                collectionItemsLoader: nil, readerService: nil, videoPlaybackService: nil, onEntityMutated: {}
            )
        }
    }
#endif
