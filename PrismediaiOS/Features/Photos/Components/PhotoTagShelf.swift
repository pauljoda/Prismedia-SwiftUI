import SwiftUI

/// The newest photos with one tag. They load once the row comes near the screen.
struct PhotoTagShelf: View {
    private struct Request: Hashable {
        let filters: PhotoFilters
        let contentRevision: Int
        let allowsNsfwContent: Bool
    }

    @Environment(PrismediaAppEnvironment.self) private var environment
    @State private var photos: [EntityThumbnail] = []
    let title: String
    let count: Int
    let filters: PhotoFilters
    let service: any PhotoTimelineLoading
    let open: () -> Void
    let openPhoto: (Int) -> Void

    private static let limit = 16
    private static let size = CGSize(width: 112, height: 112)

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: open) {
                HStack(spacing: PrismediaSpacing.small) {
                    Text(title).font(.headline).lineLimit(1)
                    Text(count, format: .number)
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(PrismediaColor.textSecondary)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(PrismediaColor.textMuted)
                }
                .padding(.horizontal, PrismediaSpacing.large)
                .frame(minHeight: 44)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(.isHeader)
            ScrollView(.horizontal) {
                LazyHStack(spacing: 3) {
                    ForEach(0..<min(Self.limit, count), id: \.self) { index in
                        let photo = photos.indices.contains(index) ? photos[index] : nil
                        Button {
                            openPhoto(index)
                        } label: {
                            PhotoThumbnailImage(photo: photo, size: Self.size)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(photo?.title ?? String(localized: "Photo"))
                    }
                }
            }
            .frame(height: Self.size.height)
            .contentMargins(.horizontal, PrismediaSpacing.large, for: .scrollContent)
            .scrollIndicators(.hidden)
        }
        .task(
            id: Request(
                filters: filters, contentRevision: environment.contentRevision,
                allowsNsfwContent: environment.allowsNsfwContent)
        ) {
            if let page = try? await service.photos(filters, offset: 0, limit: Self.limit) { photos = page.items }
        }
    }
}

#if DEBUG && os(iOS)
    #Preview("Photo Tag Shelf") {
        PhotosPreview { photos in
            PhotoTagShelf(title: "hiking", count: 185, filters: PhotoFilters(), service: photos.service, open: {}) {
                _ in
            }
        }
    }
#endif
