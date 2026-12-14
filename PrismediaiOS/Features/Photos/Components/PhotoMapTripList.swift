import SwiftUI

/// Every trip beside the map. On phones they are a strip below it.
struct PhotoMapTripList: View {
    let trips: [PhotoTrip]
    let isWide: Bool
    let choose: (PhotoTrip) -> Void
    let close: () -> Void

    private static let coverSize: CGFloat = 56

    var body: some View {
        VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
            HStack {
                Text("Trips").font(.headline).accessibilityAddTraits(.isHeader)
                Spacer()
                Button("Close", systemImage: "xmark", action: close)
                    .labelStyle(.iconOnly)
                    .foregroundStyle(PrismediaColor.textSecondary)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(.rect)
                    .buttonStyle(.plain)
            }
            .padding(.leading, PrismediaSpacing.large)
            .padding(.trailing, PrismediaSpacing.small)
            if isWide {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(trips) { trip in
                            row(trip)
                                .padding(.horizontal, PrismediaSpacing.large)
                                .padding(.vertical, PrismediaSpacing.small)
                        }
                    }
                }
            } else {
                ScrollView(.horizontal) {
                    LazyHStack(spacing: PrismediaSpacing.large) {
                        ForEach(trips) { row($0).frame(width: 240) }
                    }
                    .scrollTargetLayout()
                }
                .frame(height: Self.coverSize)
                .scrollTargetBehavior(.viewAligned)
                .contentMargins(.horizontal, PrismediaSpacing.large, for: .scrollContent)
                .scrollIndicators(.hidden)
                .padding(.bottom, PrismediaSpacing.large)
            }
        }
        .padding(.top, PrismediaSpacing.small)
        .accessibilityIdentifier("photos.map.trips")
    }

    private func row(_ trip: PhotoTrip) -> some View {
        Button {
            choose(trip)
        } label: {
            HStack(spacing: PrismediaSpacing.medium) {
                PhotoThumbnailImage(
                    photo: trip.covers.first, size: CGSize(width: Self.coverSize, height: Self.coverSize)
                )
                .clipShape(.rect(cornerRadius: PrismediaRadius.compact))
                VStack(alignment: .leading, spacing: PrismediaSpacing.extraExtraSmall) {
                    Text(trip.name).font(.subheadline.weight(.semibold)).lineLimit(1)
                    Text("\(PhotoDateText.days(trip.days)) · \(trip.count.formatted())")
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(PrismediaColor.textSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}

#if DEBUG && os(iOS)
    #Preview("Photo Map Trips") {
        PhotosPreview { _ in
            PhotoMapTripList(trips: PhotosPreviewLibrary.trips, isWide: false, choose: { _ in }, close: {})
                .frame(maxWidth: .infinity)
        }
    }

    #Preview("Photo Map Trips, Wide") {
        PhotosPreview { _ in
            PhotoMapTripList(trips: PhotosPreviewLibrary.trips, isWide: true, choose: { _ in }, close: {})
                .frame(maxWidth: 330)
        }
    }
#endif
