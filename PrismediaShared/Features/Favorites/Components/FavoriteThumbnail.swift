import SwiftUI

#if os(iOS) || os(macOS)
    /// Open details with a tap, with personal actions in the artwork menu.
    struct FavoriteThumbnail: View {
        @Environment(PrismediaAppRouter.self) private var router
        @Environment(MusicPlayerController.self) private var player
        @Environment(\.entityMediaSequence) private var mediaSequence

        let item: EntityThumbnail
        let dependencies: EntityDetailDependencies
        let collectionItems: [CollectionEntityReference]
        let onRate: () -> Void
        let onFavorite: () -> Void
        let onCollect: () -> Void

        private var activity: DashboardActivity { DashboardActivity(item: item) }
        private var isSeries: Bool { item.kind == .videoSeries || item.kind == .videoSeason }

        var body: some View {
            EntityThumbnailNavigationSurface(
                item: item,
                actionHint: "Opens details",
                onPrimaryAction: { item in
                    router.open(entity: item, within: item.kind == .image ? mediaSequence : nil)
                }
            ) {
                if !item.isWanted && item.sourceMediaAvailability != false {
                    if MusicEntityProjection.canQueue(item) || activity.intent == .playback || isSeries {
                        Button(item.isInProgress ? "Resume" : "Play", systemImage: "play.fill", action: play)
                    } else if activity.intent == .resumeBook {
                        Button(item.isInProgress ? activity.buttonTitle : (activity.isListening ? "Listen" : "Read"),
                               systemImage: activity.symbol) { router.open(link: activity.resumeLink) }
                    }
                }
                if dependencies.mutator != nil {
                    Button(item.isFavorite ? "Remove from Favorites" : "Add to Favorites",
                           systemImage: item.isFavorite ? "heart.slash" : "heart", action: onFavorite)
                    Button(item.rating == nil ? "Rate" : "Edit Rating", systemImage: "star", action: onRate)
                }
                if !collectionItems.isEmpty {
                    Button("Add to Collection", systemImage: "rectangle.stack.badge.plus", action: onCollect)
                }
                Button("Open Details", systemImage: "info.circle") { router.open(entity: item) }
            }
        }

        private func play() {
            if MusicEntityProjection.canQueue(item) {
                player.play(tracks: [MusicTrack(thumbnail: item)], queueMode: .ordered,
                            startSeconds: item.isFinished ? 0 : item.resumeSeconds ?? 0)
            } else if isSeries {
                let loader = dependencies.detailLoader
                Task {
                    let resolver = VideoContainerProgressService(loader: loader, mutator: nil)
                    if let detail = try? await loader.loadEntity(id: item.id),
                        let episode = try? await resolver.loadProgressEpisode(for: detail),
                        let link = VideoProgressPlaybackRoute.link(for: episode) {
                        router.open(link: link)
                    } else {
                        router.open(entity: item)
                    }
                }
            } else {
                router.open(link: activity.resumeLink)
            }
        }
    }

    #if DEBUG
        #Preview("Favorite") {
            PreviewShell(signedIn: true) {
                FavoriteThumbnail(
                    item: PrismediaPreviewData.book,
                    dependencies: EntityDetailDependencies(
                        detailLoader: DashboardPreviewDetailLoader(), mutator: nil,
                        collectionItemsLoader: nil, readerService: nil, videoPlaybackService: nil, onEntityMutated: {}
                    ),
                    collectionItems: [], onRate: {}, onFavorite: {}, onCollect: {}
                )
            }
        }
    #endif
#endif
