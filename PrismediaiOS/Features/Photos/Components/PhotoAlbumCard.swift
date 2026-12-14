import SwiftUI

/// An album's photos, name, and size.
struct PhotoAlbumCard: View {
    let album: PhotoAlbum

    private static let gap: CGFloat = 2

    var body: some View {
        VStack(alignment: .leading, spacing: PrismediaSpacing.small) {
            Color.clear
                .aspectRatio(1.4, contentMode: .fit)
                .overlay { GeometryReader { covers(in: $0.size) } }
                .background(PrismediaColor.groupedContentBackground)
                .clipShape(.rect(cornerRadius: PrismediaRadius.control))
            VStack(alignment: .leading, spacing: PrismediaSpacing.extraExtraSmall) {
                Text(album.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                Text(album.photoCount, format: .number)
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(PrismediaColor.textSecondary)
            }
        }
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    /// One large photo beside two small ones. With fewer photos they share the space evenly.
    @ViewBuilder
    private func covers(in size: CGSize) -> some View {
        let photos = Array(album.covers.prefix(3))
        if photos.isEmpty {
            Image(systemName: "photo.on.rectangle.angled")
                .font(.title)
                .foregroundStyle(PrismediaColor.textMuted)
                .frame(width: size.width, height: size.height)
        } else {
            let side = photos.count == 1 ? 0 : (size.width - Self.gap) / (photos.count == 2 ? 2 : 3)
            HStack(spacing: Self.gap) {
                PhotoThumbnailImage(
                    photo: photos[0],
                    size: CGSize(width: size.width - (side == 0 ? 0 : side + Self.gap), height: size.height))
                if photos.count > 1 {
                    VStack(spacing: Self.gap) {
                        ForEach(photos.dropFirst()) { photo in
                            PhotoThumbnailImage(
                                photo: photo,
                                size: CGSize(
                                    width: side,
                                    height: photos.count == 2 ? size.height : (size.height - Self.gap) / 2))
                        }
                    }
                }
            }
        }
    }
}

#if DEBUG && os(iOS)
    #Preview("Photo Album Cards") {
        PhotosPreview { _ in
            ScrollView {
                LazyVGrid(columns: [GridItem(), GridItem()]) {
                    ForEach(PhotosPreviewLibrary.albums) { PhotoAlbumCard(album: $0) }
                }
                .padding(PrismediaSpacing.large)
            }
        }
    }
#endif
