import SwiftUI

/// Earlier years that have photos from today's date.
struct PhotoAnniversaries: View {
    let days: [LocalDay]
    let store: PhotoTimelineStore
    let open: (LocalDay) -> Void

    private static let size = CGSize(width: 148, height: 98)

    var body: some View {
        VStack(alignment: .leading, spacing: PrismediaSpacing.small) {
            Text("On This Day")
                .font(.headline)
                .padding(.horizontal, PrismediaSpacing.large)
                .accessibilityAddTraits(.isHeader)
            ScrollView(.horizontal) {
                HStack(spacing: PrismediaSpacing.small) {
                    ForEach(days, id: \.self) { day in
                        Button {
                            open(day)
                        } label: {
                            PhotoThumbnailImage(photo: store.cover(for: day), size: Self.size)
                                .overlay(alignment: .bottomLeading) {
                                    Text(verbatim: String(day.year))
                                        .font(.headline)
                                        .foregroundStyle(PrismediaColor.onMedia)
                                        .padding(PrismediaSpacing.small)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .background {
                                            LinearGradient(
                                                colors: [.clear, .black.opacity(0.7)], startPoint: .top,
                                                endPoint: .bottom)
                                        }
                                }
                                .clipShape(.rect(cornerRadius: PrismediaRadius.compact))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(PhotoDateText.day(day))
                    }
                }
                .padding(.horizontal, PrismediaSpacing.large)
            }
            .scrollIndicators(.hidden)
        }
        .padding(.vertical, PrismediaSpacing.medium)
        .task(id: store.need(days)) { await store.loadCovers(for: days) }
    }
}

#if DEBUG && os(iOS)
    #Preview("Photo Anniversaries") {
        PhotosPreview { photos in
            PhotoAnniversaries(
                days: PhotosPreviewLibrary.timeline.days.compactMap(\.date),
                store: PhotoTimelineStore(service: photos.service)
            ) { _ in }
        }
    }
#endif
