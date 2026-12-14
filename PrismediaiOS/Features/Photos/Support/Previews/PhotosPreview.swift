#if DEBUG && os(iOS)
    import SwiftUI

    /// Shows a part of the Photos section with everything around it that it needs.
    struct PhotosPreview<Content: View>: View {
        @Environment(\.horizontalSizeClass) private var horizontalSizeClass
        @State private var environment: PrismediaAppEnvironment
        @State private var router = PrismediaAppRouter()
        @State private var continuity = PhotosContinuity()
        @State private var backup = PhotoBackupPreviewData.session()
        private let scenario: PhotosPreviewScenario
        private let content: (PhotosDependencies) -> Content

        init(
            _ scenario: PhotosPreviewScenario = .content,
            @ViewBuilder content: @escaping (PhotosDependencies) -> Content
        ) {
            self.scenario = scenario
            self.content = content
            _environment = State(
                initialValue: PrismediaPreviewData.model(signedIn: true, photoArtworkLoader: PhotosPreviewArtwork()))
        }

        var body: some View {
            NavigationStack {
                content(photos)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .prismediaScreenBackground()
            }
            .photosPresentations()
            .environment(environment)
            .environment(router)
            .environment(backup)
            .tint(PrismediaColor.accent)
            .preferredColorScheme(.dark)
        }

        private var photos: PhotosDependencies {
            PhotosDependencies(
                service: PhotosPreviewService(scenario: scenario),
                detail: EntityDetailDependencies(
                    detailLoader: PhotosPreviewDetailLoader(), mutator: nil, collectionItemsLoader: nil,
                    readerService: nil, videoPlaybackService: nil, onEntityMutated: {},
                    imageSourceLoader: PhotosPreviewDetailLoader()),
                userID: PhotosPreviewLibrary.userID, isAdministrator: true, continuity: continuity,
                isCompact: horizontalSizeClass == .compact)
        }
    }
#endif
