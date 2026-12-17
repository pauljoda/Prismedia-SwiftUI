#if os(iOS)
    import SwiftUI

    struct EntityDetailPlatformOverviewView<DefaultOverview: View>: View {
        let presentation: EntityDetailPresentation
        let previewPath: String?
        let showsArtwork: Bool
        @ViewBuilder let defaultOverview: () -> DefaultOverview

        @Environment(\.horizontalSizeClass) private var horizontalSizeClass
        @Environment(\.dynamicTypeSize) private var dynamicTypeSize

        var body: some View {
            if presentation.detail.kind.isStandaloneVideo || presentation.detail.kind == .gallery || presentation.usesBookCover
                || presentation.isReferenceProfile || (horizontalSizeClass == .compact && presentation.usesCompactCover)
            {
                ZStack(alignment: .bottomLeading) {
                    if horizontalSizeClass == .regular, showsArtwork, let path = presentation.heroPath {
                        EntityDetailHeroView(
                            heroPath: path,
                            posterPath: nil,
                            title: presentation.detail.title,
                            systemImage: presentation.systemImage,
                            posterKind: presentation.detail.kind
                        )
                    }
                    coverAndTitle
                }
            } else {
                defaultOverview()
            }
        }

        private var coverAndTitle: some View {
            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: PrismediaSpacing.large))
                : AnyLayout(HStackLayout(spacing: PrismediaSpacing.extraLarge))
            return layout {
                if showsArtwork, let path = presentation.posterPath ?? previewPath {
                    EntityDetailPosterView(
                        posterPath: path,
                        title: presentation.detail.title,
                        systemImage: presentation.systemImage,
                        kind: presentation.detail.kind,
                        compactCover: true
                    )
                    .fixedSize(horizontal: true, vertical: false)
                }
                VStack(alignment: .leading, spacing: PrismediaSpacing.small) {
                    Label(formatLabel, systemImage: formatSymbol)
                        .font(.subheadline.weight(.medium))
                        .lineLimit(nil)
                        .fixedSize(horizontal: false, vertical: true)
                        .foregroundStyle(PrismediaColor.textSecondary)
                    Text(presentation.detail.title)
                        .font(.title.bold())
                        .foregroundStyle(PrismediaColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .prismediaTextSelection()
                    if presentation.detail.kind.isStandaloneVideo, !presentation.videoMetadata.isEmpty {
                        Text(presentation.videoMetadata)
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(PrismediaColor.textSecondary)
                    } else if let author = presentation.detail.relationships.first(where: { $0.kind == .bookAuthor })?.entities.first {
                        Text(author.title)
                            .font(.subheadline)
                            .foregroundStyle(PrismediaColor.textSecondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, PrismediaSpacing.extraLarge)
            .padding(.top, PrismediaSpacing.large)
        }

        private var formatSymbol: String {
            if presentation.isReferenceProfile { return presentation.systemImage }
            if presentation.detail.kind == .gallery { return "photo.on.rectangle.angled" }
            if presentation.detail.kind == .video { return "film" }
            if presentation.detail.kind == .movie { return "movieclapper" }
            if presentation.isTelevisionContainer { return "tv" }
            return presentation.detail.bookFormat == .audio ? "headphones" : "book.pages"
        }

        private var formatLabel: String {
            switch presentation.detail.kind {
            case .book:
                if presentation.detail.bookFormat == .audio { return "Audiobook" }
                let format = presentation.detail.bookFormat == .pdf ? "PDF" : "EPUB"
                return AudiobookPlaybackProjection(detail: presentation.detail) == nil ? format : "\(format) + Audio"
            case .person, .studio, .tag: return presentation.detail.kind.displayLabel
            case .gallery: return "Gallery"
            case .video: return "Video"
            case .movie: return "Movie"
            case .videoSeries: return "TV Series"
            case .videoSeason: return "TV Season"
            case .comicSeries: return "Series"
            case .comicVolume: return "Volume"
            default:
                switch presentation.detail.capability(EntityComicInstallmentMetadataCapability.self)?.installmentKind {
                case .issue?: return "Issue"
                case .special?: return "Special"
                case .oneShot?: return "One-shot"
                default: return "Chapter"
                }
            }
        }
    }

    #if DEBUG
        #Preview("iOS Entity Detail Overview") {
            EntityDetailPlatformOverviewView(
                presentation: EntityDetailPresentation(detail: EntityDetailPreviewFixture.detail),
                previewPath: nil,
                showsArtwork: true
            ) {
                Text("Overview")
            }
        }
    #endif
#endif
