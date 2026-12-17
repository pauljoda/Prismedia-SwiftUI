import SwiftUI

/// An album's photos, name, and size.
struct PhotoAlbumCard: View {
    let album: PhotoAlbum

    var body: some View {
        VStack(alignment: .leading, spacing: PrismediaSpacing.small) {
            PhotoAlbumMosaic(album: album)
            VStack(alignment: .leading, spacing: PrismediaSpacing.extraExtraSmall) {
                Text(album.title).font(.subheadline.weight(.semibold)).fixedSize(horizontal: false, vertical: true)
                Text(album.photoCountLabel)
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(PrismediaColor.textSecondary)
            }
        }
        .multilineTextAlignment(.leading)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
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
