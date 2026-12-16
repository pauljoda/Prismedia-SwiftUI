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
            if horizontalSizeClass == .compact, presentation.isComic {
                // Reading owns the primary action directly below this cover and title.
                let layout = dynamicTypeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: PrismediaSpacing.large))
                    : AnyLayout(HStackLayout(spacing: PrismediaSpacing.extraLarge))
                layout {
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
                        Label(comicLabel, systemImage: "book.pages")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(PrismediaColor.textSecondary)
                        Text(presentation.detail.title)
                            .font(.title.bold())
                            .foregroundStyle(PrismediaColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .prismediaTextSelection()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.horizontal, PrismediaSpacing.extraLarge)
                .padding(.top, PrismediaSpacing.large)
            } else {
                defaultOverview()
            }
        }

        private var comicLabel: String {
            switch presentation.detail.kind {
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
