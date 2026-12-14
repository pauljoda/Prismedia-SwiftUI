import SwiftUI

/// A photo on the map that stands for everything taken around it. The map writes its name below.
struct PhotoMapMarker: View {
    let place: PhotoMapPlace
    let isSelected: Bool
    let size: CGFloat

    /// From here on, counts are rounded to keep the badge short.
    private static let roundedFrom = 10_000

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: PrismediaRadius.control)
        PhotoThumbnailImage(photo: place.cover, size: CGSize(width: size, height: size))
            .clipShape(shape)
            .overlay { shape.strokeBorder(PrismediaColor.onMedia.opacity(isSelected ? 1 : 0.85), lineWidth: 2) }
            .background {
                if isSelected {
                    shape.inset(by: -3).fill(PrismediaColor.materialSpectrumBlue)
                }
            }
            .shadow(color: .black.opacity(0.6), radius: 6, y: 3)
            .overlay(alignment: .topTrailing) {
                if place.count > 1 {
                    Text(place.count, format: place.count < Self.roundedFrom ? .number : .number.notation(.compactName))
                        .font(.system(size: 11, weight: .semibold).monospacedDigit())
                        .foregroundStyle(isSelected ? PrismediaColor.onAccent : PrismediaColor.onMedia)
                        .padding(.horizontal, 6)
                        .frame(minWidth: 20, minHeight: 20)
                        .background(
                            isSelected ? AnyShapeStyle(PrismediaColor.onMedia) : AnyShapeStyle(Self.badge),
                            in: .rect(cornerRadius: PrismediaRadius.badge)
                        )
                        .fixedSize()
                        .offset(x: 8, y: -7)
                }
            }
    }

    private static let badge = PrismediaColor.elevatedContentBackground
}

#if DEBUG && os(iOS)
    #Preview("Photo Map Markers") {
        PhotosPreview { _ in
            HStack(spacing: PrismediaSpacing.extraLarge) {
                PhotoMapMarker(place: PhotosPreviewLibrary.places[0], isSelected: false, size: 48)
                PhotoMapMarker(place: PhotosPreviewLibrary.places[2], isSelected: true, size: 48)
            }
        }
    }
#endif
