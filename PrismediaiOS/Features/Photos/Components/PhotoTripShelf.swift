import SwiftUI

/// Trips that could become an album, in a row.
struct PhotoTripShelf: View {
    let trips: [PhotoTrip]
    let open: (PhotoTrip) -> Void
    let makeAlbum: (PhotoTrip) -> Void
    let dismiss: (PhotoTrip) -> Void
    let rename: (PhotoTrip, String?) async throws -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: PrismediaSpacing.medium) {
            Text("Suggested Albums")
                .font(.title3.weight(.semibold))
                .padding(.horizontal, PrismediaSpacing.large)
                .accessibilityAddTraits(.isHeader)
            ScrollView(.horizontal) {
                LazyHStack(spacing: PrismediaSpacing.medium) {
                    ForEach(trips) { trip in
                        PhotoTripCard(
                            trip: trip, open: { open(trip) }, makeAlbum: { makeAlbum(trip) },
                            dismiss: { dismiss(trip) }, rename: { try await rename(trip, $0) }
                        )
                        .frame(width: 300)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.viewAligned)
            .contentMargins(.horizontal, PrismediaSpacing.large, for: .scrollContent)
            .scrollIndicators(.hidden)
        }
    }
}

#if DEBUG && os(iOS)
    #Preview("Photo Trips") {
        PhotosPreview { _ in
            PhotoTripShelf(
                trips: PhotosPreviewLibrary.trips, open: { _ in }, makeAlbum: { _ in }, dismiss: { _ in },
                rename: { _, _ in })
        }
    }
#endif
