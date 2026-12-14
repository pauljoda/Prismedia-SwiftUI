#if os(iOS)
    import SwiftUI

    /// Opens the sheets and covers of the Photos pages above the tabs and the sidebar. Folding an iPhone swaps
    /// those, and with them every page, which would close whatever a page had opened by itself.
    @Observable
    @MainActor
    final class PhotosPresenter {
        struct Presentation: Identifiable {
            let id = UUID()
            let content: AnyView
            /// The tile that a photo grows out of and goes back to.
            var source: (() -> PhotoTileID?)?
        }

        var cover: Presentation?
        var sheet: Presentation?
        @ObservationIgnored private var onCoverClose: (() -> Void)?

        func showCover(_ content: some View, from source: (() -> PhotoTileID?)? = nil, onClose: (() -> Void)? = nil) {
            onCoverClose = onClose
            cover = Presentation(content: AnyView(content), source: source)
        }

        func showSheet(_ content: some View) { sheet = Presentation(content: AnyView(content)) }

        func closeSheet() { sheet = nil }

        func coverDidClose() {
            onCoverClose?()
            onCoverClose = nil
        }

        /// Shows a loaded photo over the whole screen, from where all photos around it can be reached.
        func open(_ position: Int, of store: PhotoTimelineStore, photos: PhotosDependencies) {
            guard store.photo(at: position) != nil else { return }
            var hasChanges = false
            store.viewedPosition = position
            showCover(
                PhotoViewer(photos: photos, store: store, opening: position) { hasChanges = true },
                from: { PhotoTileID(store: store, position: store.viewedPosition ?? position) }
            ) {
                store.viewedPosition = nil
                if hasChanges {
                    photos.detail.onEntityMutated()
                } else if store.isOutdated {
                    Task { await store.reload() }
                }
            }
        }
    }
#endif
