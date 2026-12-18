import SwiftUI

#if os(iOS) || os(macOS)
    /// The title always opens details. The accessory gives direct access to personal actions.
    struct FavoritesItemRow: View {
        @Environment(PrismediaAppRouter.self) private var router
        @Environment(MusicPlayerController.self) private var player
        @Environment(\.dynamicTypeSize) private var typeSize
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
            HStack(spacing: PrismediaSpacing.small) {
                Button {
                    router.open(entity: item, within: item.kind == .image ? mediaSequence : nil)
                } label: {
                    let layout = typeSize.isAccessibilitySize
                        ? AnyLayout(VStackLayout(alignment: .leading, spacing: PrismediaSpacing.small))
                        : AnyLayout(HStackLayout(spacing: PrismediaSpacing.medium))
                    layout {
                        DashboardActivityArtwork(item: item, height: 84).frame(width: 76)
                        VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
                            Label(item.kind.displayLabel, systemImage: item.kind.thumbnailFallbackSystemImage)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(PrismediaColor.entityAccent(for: item.kind))
                            Text(item.title)
                                .font(.headline)
                                .foregroundStyle(PrismediaColor.textPrimary)
                            if let subtitle = item.subtitle, !subtitle.isEmpty, subtitle != item.title {
                                Text(subtitle).font(.subheadline)
                            }
                            HStack(spacing: PrismediaSpacing.extraSmall) {
                                if item.isFavorite {
                                    Image(systemName: "heart.fill").accessibilityLabel("Favorite")
                                }
                                if let rating = item.rating, rating > 0 {
                                    HStack(spacing: 1) {
                                        ForEach(1...5, id: \.self) { index in
                                            Image(systemName: index <= rating ? "star.fill" : "star")
                                        }
                                    }
                                    .accessibilityElement(children: .ignore)
                                    .accessibilityLabel("\(rating) out of 5 stars")
                                } else {
                                    Text("Unrated")
                                }
                            }
                            .font(.caption)
                        }
                        .foregroundStyle(PrismediaColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    }
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                PrismediaButton("Actions for \(item.title)", systemImage: "ellipsis", form: .actionIcon, menuContent: {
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
                })
            }
            .padding(PrismediaSpacing.medium)
            .background(PrismediaColor.elevatedContentBackground, in: .rect(cornerRadius: PrismediaRadius.control))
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
                FavoritesItemRow(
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
