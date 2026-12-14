#if os(iOS)
    import SwiftUI

    /// Shows what the views inside it open through the ``PhotosPresenter``.
    private struct PhotosPresentationsModifier: ViewModifier {
        private struct Zoom: ViewModifier {
            let source: (() -> PhotoTileID?)?
            let namespace: Namespace.ID

            func body(content: Content) -> some View {
                if let source = source?() {
                    content.navigationTransition(.zoom(sourceID: source, in: namespace))
                } else {
                    content
                }
            }
        }

        @Environment(MusicPlaybackComposition.self) private var music: MusicPlaybackComposition?
        @State private var presenter = PhotosPresenter()
        @Namespace private var namespace

        func body(content: Content) -> some View {
            content
                .environment(presenter)
                .environment(\.photoNamespace, namespace)
                .fullScreenCover(item: $presenter.cover, onDismiss: presenter.coverDidClose) { cover in
                    // Whatever a cover opens has to be above the cover.
                    cover.content
                        .environment(music?.controller)
                        .modifier(PhotosPresentationsModifier())
                        .modifier(Zoom(source: cover.source, namespace: namespace))
                }
                .sheet(item: $presenter.sheet) { $0.content }
        }
    }

    extension View {
        /// Keeps sheets and covers of the Photos pages inside this view open while the pages are replaced.
        func photosPresentations() -> some View { modifier(PhotosPresentationsModifier()) }
    }
#endif
