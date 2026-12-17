import SwiftUI

/// Suggests a trip as an album, with its route and some of its photos.
struct PhotoTripCard: View {
    let trip: PhotoTrip
    let open: () -> Void
    let makeAlbum: () -> Void
    let dismiss: () -> Void
    /// Saves a name, or nil for the original one.
    let rename: (String?) async throws -> Void

    private static let height: CGFloat = 150
    private static let gap: CGFloat = 2

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: open) {
                VStack(alignment: .leading, spacing: PrismediaSpacing.medium) {
                    Color.clear
                        .frame(height: Self.height)
                        .overlay { GeometryReader { pictures(width: $0.size.width) } }
                        .clipped()
                        .overlay(alignment: .topTrailing) { badge }
                    VStack(alignment: .leading, spacing: PrismediaSpacing.extraExtraSmall) {
                        Text(trip.name).font(.headline).fixedSize(horizontal: false, vertical: true)
                        Text("\(PhotoDateText.days(trip.days)) · \(trip.count.formatted())")
                            .font(.footnote.monospacedDigit())
                            .foregroundStyle(PrismediaColor.textSecondary)
                    }
                    .padding(.horizontal, PrismediaSpacing.medium)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            HStack {
                Button("Make Album", systemImage: "rectangle.stack.badge.plus", action: makeAlbum)
                    .font(.subheadline.weight(.semibold))
                    .frame(minHeight: 44)
                Spacer()
                if let isRenamed = trip.isRenamed {
                    PhotoRenameButton(title: "Rename Trip", name: trip.name, isRenamed: isRenamed, save: rename)
                }
                Button("Dismiss", systemImage: "xmark", action: dismiss)
                    .labelStyle(.iconOnly)
                    .foregroundStyle(PrismediaColor.textSecondary)
                    .frame(minWidth: 44, minHeight: 44)
            }
            .buttonStyle(.borderless)
            .padding(.horizontal, PrismediaSpacing.medium)
        }
        .background(PrismediaColor.groupedContentBackground)
        .clipShape(.rect(cornerRadius: PrismediaRadius.card))
        .overlay {
            RoundedRectangle(cornerRadius: PrismediaRadius.card)
                .strokeBorder(PrismediaColor.borderSubtle, style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
        }
    }

    private var badge: some View {
        Text("Suggestion")
            .font(.caption2.weight(.semibold))
            .foregroundStyle(PrismediaColor.onMedia)
            .padding(.horizontal, PrismediaSpacing.small)
            .padding(.vertical, PrismediaSpacing.extraSmall)
            .background(PrismediaColor.elevatedContentBackground, in: .rect(cornerRadius: PrismediaRadius.badge))
            .padding(PrismediaSpacing.small)
    }

    private func pictures(width: CGFloat) -> some View {
        let route = trip.stops.count > 1 ? (width * 0.4).rounded() : 0
        let photos = Array(trip.covers.prefix(trip.covers.count >= 4 ? 4 : 2))
        let columns = CGFloat(min(2, max(1, photos.count)))
        let rows = photos.count == 4 ? 2 : 1
        let size = CGSize(
            width: (width - route - Self.gap * (columns - 1)) / columns,
            height: (Self.height - Self.gap * CGFloat(rows - 1)) / CGFloat(rows))
        return HStack(spacing: 0) {
            if route > 0 { PhotoRouteShape(stops: trip.stops).frame(width: route, height: Self.height) }
            VStack(spacing: Self.gap) {
                ForEach(0..<rows, id: \.self) { row in
                    HStack(spacing: Self.gap) {
                        ForEach(photos.dropFirst(row * 2).prefix(2)) { PhotoThumbnailImage(photo: $0, size: size) }
                    }
                }
            }
        }
    }
}

#if DEBUG && os(iOS)
    #Preview("Photo Trip Card") {
        PhotosPreview { _ in
            PhotoTripCard(
                trip: PhotosPreviewLibrary.trips[0], open: {}, makeAlbum: {}, dismiss: {}, rename: { _ in })
        }
    }
#endif
