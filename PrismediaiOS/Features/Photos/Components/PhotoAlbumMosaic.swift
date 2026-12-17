import SwiftUI

/// The same cover geometry on album shelves and detail pages.
struct PhotoAlbumMosaic: View {
    let album: PhotoAlbum
    private static let gap = PrismediaSpacing.extraExtraSmall

    var body: some View {
        Color.clear
            .aspectRatio(1.4, contentMode: .fit)
            .overlay { GeometryReader { covers(in: $0.size) } }
            .background(PrismediaColor.groupedContentBackground)
            .clipShape(.rect(cornerRadius: PrismediaRadius.control))
            .accessibilityHidden(true)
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
    #Preview("Album covers") {
        PhotosPreview { _ in
            ForEach(PhotosPreviewLibrary.albums.prefix(2)) { PhotoAlbumMosaic(album: $0) }
        }
    }
#endif
