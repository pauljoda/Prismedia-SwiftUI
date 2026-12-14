import SwiftUI

/// Adds a photo to the favorites or takes it out again.
struct PhotoFavoriteButton: View {
    let isFavorite: Bool
    let action: () -> Void

    var body: some View {
        Button(
            isFavorite ? "Remove from Favorites" : "Add to Favorites",
            systemImage: isFavorite ? "heart.fill" : "heart", action: action
        )
        .labelStyle(.iconOnly)
        .font(.title3)
        .buttonStyle(.borderless)
        .frame(minWidth: 44, minHeight: 44)
    }
}

#if DEBUG && os(iOS)
    #Preview("Photo Favorite Buttons") {
        PhotosPreview { _ in
            HStack {
                PhotoFavoriteButton(isFavorite: false) {}
                PhotoFavoriteButton(isFavorite: true) {}
            }
        }
    }
#endif
