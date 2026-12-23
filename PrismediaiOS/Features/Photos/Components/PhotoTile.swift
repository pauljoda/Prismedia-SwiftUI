import SwiftUI

/// One photo in the timeline.
struct PhotoTile: View {
    let photo: EntityThumbnail?
    let size: CGSize
    var isSelecting = false
    var isSelected = false

    var body: some View {
        PhotoThumbnailImage(photo: photo, size: size)
            .overlay(alignment: .bottomLeading) { marks }
            .overlay { if isSelecting { selection } }
            .clipShape(.rect(cornerRadius: isSelected ? PrismediaRadius.compact : 0))
            .scaleEffect(isSelected ? 0.92 : 1)
            .animation(.snappy(duration: 0.15), value: isSelected)
            .accessibilityElement()
            .accessibilityLabel(photo?.title ?? String(localized: "Photo"))
            .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    @ViewBuilder
    private var marks: some View {
        let isFavorite = photo?.isFavorite == true
        let duration = PhotoDateText.duration(photo?.durationSeconds)
        // Most photos have no marks, and an empty shadow still costs time while scrolling.
        if isFavorite || duration != nil {
            HStack(spacing: PrismediaSpacing.extraSmall) {
                if isFavorite { Image(systemName: "heart.fill") }
                if let duration { Text(duration).monospacedDigit() }
            }
            .font(.caption2.weight(.semibold))
            .foregroundStyle(PrismediaColor.onMedia)
            .shadow(color: .black.opacity(0.7), radius: 2)
            .padding(PrismediaSpacing.small)
        }
    }

    private var selection: some View {
        Color.black.opacity(isSelected ? 0.25 : 0)
            .overlay(alignment: .bottomTrailing) {
                PhotoCheckmark(isSelected: isSelected).padding(PrismediaSpacing.small)
            }
    }
}

#if DEBUG && os(iOS)
    #Preview("Photo Tiles") {
        PhotosPreview { _ in
            HStack(spacing: 3) {
                PhotoTile(photo: PhotosPreviewLibrary.photos[0], size: CGSize(width: 120, height: 120))
                PhotoTile(
                    photo: PhotosPreviewLibrary.photos[1], size: CGSize(width: 120, height: 120), isSelecting: true,
                    isSelected: true)
            }
        }
    }
#endif
