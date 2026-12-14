import SwiftUI

/// A list to review with its next photos, for screens with room to show them.
struct PhotoReviewListCard: View {
    @State private var photos: [EntityThumbnail] = []
    @State private var width: CGFloat = 0
    let title: String
    let systemImage: String
    let count: Int?
    /// Loads the photos to show. They load again when this changes.
    let loadID: AnyHashable
    let load: (_ limit: Int) async -> [EntityThumbnail]
    let open: () -> Void

    private static let limit = 6
    private static let spacing: CGFloat = 3
    /// The narrowest a photo may get before one less is shown.
    private static let photoWidth: CGFloat = 84

    var body: some View {
        Button(action: open) {
            VStack(alignment: .leading, spacing: PrismediaSpacing.medium) {
                HStack(spacing: PrismediaSpacing.small) {
                    Label(title, systemImage: systemImage).font(.headline).lineLimit(1)
                    Spacer()
                    if let count {
                        Text(count, format: .number)
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(PrismediaColor.textSecondary)
                    }
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(PrismediaColor.textMuted)
                }
                // Symbols differ in height, and the photos of neighboring cards have to line up.
                .frame(height: 28)
                cover
            }
            .padding(PrismediaSpacing.medium)
            .background(PrismediaColor.groupedContentBackground, in: .rect(cornerRadius: PrismediaRadius.card))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .foregroundStyle(count == 0 ? PrismediaColor.textSecondary : PrismediaColor.textPrimary)
        .accessibilityElement(children: .combine)
        .task(id: loadID) {
            let loaded = await load(Self.limit)
            if !Task.isCancelled { photos = loaded }
        }
    }

    private var cover: some View {
        let shown = max(1, min(Self.limit, Int((width + Self.spacing) / (Self.photoWidth + Self.spacing))))
        let side = max(0, (width - Self.spacing * CGFloat(shown - 1)) / CGFloat(shown))
        // The photos must not decide how wide the card is, because they are sized to fit it.
        return Color.clear
            .frame(height: Self.photoWidth)
            .overlay(alignment: .leading) {
                if count == 0 {
                    Image(systemName: "checkmark")
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(PrismediaColor.textMuted)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(PrismediaColor.controlFill.opacity(0.5))
                } else {
                    HStack(spacing: Self.spacing) {
                        ForEach(0..<min(shown, count ?? shown), id: \.self) { index in
                            PhotoThumbnailImage(
                                photo: photos.indices.contains(index) ? photos[index] : nil,
                                size: CGSize(width: side, height: Self.photoWidth))
                        }
                    }
                }
            }
            .clipShape(.rect(cornerRadius: PrismediaRadius.compact))
            .onGeometryChange(for: CGFloat.self, of: \.size.width) { width = $0 }
            .accessibilityHidden(true)
    }
}

#if DEBUG && os(iOS)
    #Preview("Photo Review List Card") {
        PhotosPreview { _ in
            PhotoReviewListCard(
                title: "Duplicates", systemImage: "plus.square.on.square", count: 23, loadID: 0,
                load: { Array(PhotosPreviewLibrary.photos.prefix($0)) }, open: {})
        }
    }
#endif
