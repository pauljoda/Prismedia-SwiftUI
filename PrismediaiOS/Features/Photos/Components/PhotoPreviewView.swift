#if os(iOS)
    import SwiftUI

    /// Shows a few photos over the whole screen, to look at them closely before deciding.
    struct PhotoPreviewView: View {
        @Environment(\.dismiss) private var dismiss
        @State private var contentLoader: EntityMediaContentLoader
        @State private var index: Int?
        @State private var showsControls = true
        let shown: [EntityThumbnail]

        init(_ shown: [EntityThumbnail], opening index: Int, photos: PhotosDependencies) {
            self.shown = shown
            _index = State(initialValue: index)
            _contentLoader = State(
                initialValue: EntityMediaContentLoader(
                    detailLoader: photos.detail.detailLoader, sourceLoader: photos.detail.imageSourceLoader,
                    retainedItems: []))
        }

        var body: some View {
            NavigationStack {
                PhotoPager(positions: shown.indices, position: $index) { position in
                    PhotoViewerPage(
                        photo: shown[position], contentLoader: contentLoader,
                        isActive: position == index, showsControls: showsControls
                    ) {
                        withAnimation(.easeOut(duration: 0.2)) { showsControls.toggle() }
                    }
                }
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        PrismediaToolbarActionButton("Close", systemImage: "xmark") { dismiss() }
                    }
                    ToolbarItem(placement: .principal) {
                        if shown.count > 1 {
                            PhotoViewerTitle(title: String(localized: "\((index ?? 0) + 1) of \(shown.count)"))
                        }
                    }
                }
                .toolbarBackground(.hidden, for: .navigationBar)
                .toolbarVisibility(showsControls ? .visible : .hidden, for: .navigationBar)
                .statusBarHidden(!showsControls)
            }
            .suppressesMusicMiniPlayer()
        }
    }

    #if DEBUG
        #Preview("Photo Preview") {
            PhotosPreview {
                PhotoPreviewView(PhotosPreviewLibrary.groups[0].members.map(\.photo), opening: 0, photos: $0)
            }
        }
    #endif
#endif
