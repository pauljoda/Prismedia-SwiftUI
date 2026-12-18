import SwiftUI

struct EntityThumbnailCaptionView: View {
    @Environment(\.usesLibraryGridCaption) private var libraryCaption
    @Environment(\.wrapsShelfTitles) private var wrapsShelfTitles
    @Environment(\.dynamicTypeSize) private var typeSize

    let item: EntityThumbnail
    let subtitle: String?
    let subtitleLineLimit: Int?
    let horizontalPadding: CGFloat

    init(
        item: EntityThumbnail,
        subtitle: String? = nil,
        subtitleLineLimit: Int? = 1,
        horizontalPadding: CGFloat = PrismediaSpacing.extraSmall
    ) {
        self.item = item
        self.subtitle = subtitle ?? item.subtitle
        self.subtitleLineLimit = subtitleLineLimit
        self.horizontalPadding = horizontalPadding
    }

    var body: some View {
        VStack(alignment: .leading, spacing: PrismediaSpacing.extraExtraSmall) {
            Text(item.displayTitle)
                .font(libraryCaption ? PrismediaTypography.subsectionTitle : PrismediaTypography.cardTitle)
                .foregroundStyle(PrismediaColor.textPrimary)
                .lineLimit(wrapsShelfTitles || typeSize.isAccessibilitySize ? nil : (libraryCaption ? 2 : 1))
                .fixedSize(horizontal: false, vertical: true)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)

            if libraryCaption, !libraryDetails.isEmpty {
                Text(libraryDetails)
                    .font(.footnote)
                    .foregroundStyle(PrismediaColor.textSecondary)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                    .fixedSize(horizontal: false, vertical: true)
            } else if let subtitle = normalizedSubtitle {
                Text(subtitle)
                    .font(PrismediaTypography.compactCaption)
                    .foregroundStyle(PrismediaColor.textMuted)
                    .lineLimit(subtitleLineLimit)
                    .truncationMode(.tail)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if !libraryCaption, !item.meta.isEmpty {
                MetaChipRow(meta: item.meta)
            }
        }
        .padding(.horizontal, horizontalPadding)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .clipped()
    }

    private var libraryDetails: String {
        let detail = item.meta.first?.thumbnailAccessibilityLabel
        return [normalizedSubtitle, detail].compactMap { $0 }.joined(separator: " · ")
    }

    private var normalizedSubtitle: String? {
        guard let subtitle = subtitle?.trimmingCharacters(in: .whitespacesAndNewlines),
            !subtitle.isEmpty
        else { return nil }
        return subtitle
    }
}

#if DEBUG
    #Preview("Entity Thumbnail Caption · Hierarchy and Chips") {
        EntityThumbnailCaptionView(
            item: EntityThumbnail(
                id: UUID(),
                kind: .videoSeason,
                title: "A Season Title That Is Far Too Long for Its Thumbnail",
                subtitle: "A Series Title That Also Needs Bounded Space",
                meta: [
                    EntityThumbnailMeta(icon: "episode", label: "12"),
                    EntityThumbnailMeta(icon: "resolution", label: "4K"),
                ]
            )
        )
        .frame(width: 180)
        .padding()
        .background(PrismediaBackdrop())
    }
#endif
