#if os(iOS)
    import UIKit

    /// Land and water behind the photos. It is drawn anew while the map moves, one picture at a time, and the
    /// last picture moves along until the next one is there.
    @MainActor
    final class PhotoMapBackdrop {
        let layer = CALayer()
        /// Called when a picture is done, to see whether the map has moved on.
        var onDraw: () -> Void = {}
        /// Whether there is more to show than in the last picture.
        var isOutdated = true
        private let tiles: PhotoMapTileStore
        private var isDrawing = false
        /// The part of the flat map in the last picture, and the zoom it was drawn for.
        private var drawn: (area: CGRect, zoom: Double)?

        /// Drawn beyond each edge, as a part of the size of the screen.
        private static let margin = 0.25

        init(tiles: PhotoMapTileStore) {
            self.tiles = tiles
            layer.contentsGravity = .resize
        }

        func show(_ camera: PhotoMapCamera, size: CGSize, scale: CGFloat) {
            place(camera, size)
            guard !isDrawing, isOutdated || needsPicture(camera, size) else { return }
            isOutdated = false
            isDrawing = true
            let area = camera.visible(in: size, margin: Self.margin)
            let drawing = PhotoMapDrawing(
                area: area, camera: camera, scale: min(2, scale),
                pieces: tiles.pieces(.outlines, zoom: camera.zoom, in: area))
            Task {
                let image = await Task.detached(priority: .userInitiated) { drawing.image() }.value
                isDrawing = false
                if let image {
                    layer.contents = image
                    drawn = (area, camera.zoom)
                }
                onDraw()
            }
        }

        private func place(_ camera: PhotoMapCamera, _ size: CGSize) {
            guard let drawn else { return }
            let area = nearest(drawn.area, to: camera)
            layer.frame = CGRect(
                x: size.width / 2 + (area.minX - camera.center.x) * camera.worldSize,
                y: size.height / 2 + (area.minY - camera.center.y) * camera.worldSize,
                width: area.width * camera.worldSize, height: area.height * camera.worldSize)
        }

        private func needsPicture(_ camera: PhotoMapCamera, _ size: CGSize) -> Bool {
            guard let drawn, drawn.zoom == camera.zoom else { return true }
            return !nearest(drawn.area, to: camera).contains(camera.visible(in: size, margin: Self.margin / 3))
        }

        /// The same area in the world that is closest to the camera.
        private func nearest(_ area: CGRect, to camera: PhotoMapCamera) -> CGRect {
            area.offsetBy(dx: (camera.center.x - area.midX).rounded(), dy: 0)
        }
    }
#endif
