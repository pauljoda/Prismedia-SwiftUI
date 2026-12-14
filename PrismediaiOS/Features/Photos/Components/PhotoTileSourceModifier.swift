import SwiftUI

extension EnvironmentValues {
    /// Connects the tiles of photos with the viewer that they open.
    @Entry var photoNamespace: Namespace.ID?
}

private struct PhotoTileSourceModifier: ViewModifier {
    @Environment(\.photoNamespace) private var namespace
    let id: PhotoTileID

    func body(content: Content) -> some View {
        if let namespace {
            content.matchedTransitionSource(id: id, in: namespace)
        } else {
            content
        }
    }
}

extension View {
    /// Lets the viewer grow out of this tile, and shrink back into it.
    func photoTile(at position: Int, of store: PhotoTimelineStore) -> some View {
        modifier(PhotoTileSourceModifier(id: PhotoTileID(store: store, position: position)))
    }
}
