import SwiftUI

/// What can be done with a whole album.
struct PhotoAlbumMenuItems: View {
    let album: PhotoAlbum
    let perform: (PhotoAlbumAction) -> Void

    var body: some View {
        Button("Rename", systemImage: "pencil") { perform(.rename(album)) }
        if album.kind == .smart {
            Button("Edit Rules", systemImage: "gearshape") { perform(.editRules(album)) }
        }
        Button("Delete Album", systemImage: "trash", role: .destructive) { perform(.delete(album)) }
    }
}

#if DEBUG && os(iOS)
    #Preview("Photo Album Menu Items") {
        PhotosPreview { _ in
            List { PhotoAlbumMenuItems(album: PhotosPreviewLibrary.albums[1]) { _ in } }
        }
    }
#endif
