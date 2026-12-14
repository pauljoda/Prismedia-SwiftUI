import CoreGraphics
import Foundation

/// Draws land, water, and borders of a part of the world.
struct PhotoMapDrawing: Sendable {
    /// A tile somewhere on the flat map.
    struct Piece: Sendable {
        let tile: PhotoMapTile
        /// The square the tile covers, where the world is one unit wide.
        let square: CGRect
        /// What it may draw on. Enlarged tiles only stand in where the right ones are missing.
        let clip: CGRect?
    }

    /// The part of the flat map to draw.
    let area: CGRect
    let camera: PhotoMapCamera
    let scale: CGFloat
    let pieces: [Piece]

    /// Where a dashed line gets too long to draw all of its dashes.
    private static let lastDashedZoom = 9.0

    func image() -> CGImage? {
        let size = CGSize(width: area.width * camera.worldSize, height: area.height * camera.worldSize)
        guard
            let context = CGContext(
                data: nil, width: Int((size.width * scale).rounded(.up)), height: Int((size.height * scale).rounded(.up)),
                bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
        else { return nil }
        context.setFillColor(PhotoMapPalette.sea)
        context.fill(CGRect(x: 0, y: 0, width: context.width, height: context.height))
        // From here on one unit is a point, counted from the top.
        context.translateBy(x: 0, y: CGFloat(context.height))
        context.scaleBy(x: scale, y: -scale)
        context.setLineJoin(.round)

        // One layer after the other over all tiles, because each tile reaches a little into the next.
        let zoom = camera.zoom
        draw(in: context) { tile, _ in
            context.addPath(tile.land)
            context.setFillColor(PhotoMapPalette.land)
            context.fillPath(using: .winding)
        }
        stroke(\.rivers, PhotoMapPalette.river, width: Self.mix(0.6, 2, from: 3, to: 8, zoom), in: context)
        draw(in: context) { tile, _ in
            context.addPath(tile.water)
            context.setFillColor(PhotoMapPalette.sea)
            context.fillPath(using: .winding)
        }
        if zoom >= 3 { stroke(\.regions, PhotoMapPalette.region, width: 1, in: context) }
        stroke(\.borders, PhotoMapPalette.border, width: Self.mix(0.5, 1.2, from: 1, to: 6, zoom), in: context)
        stroke(
            \.disputedBorders, PhotoMapPalette.border, width: 1, dash: zoom < Self.lastDashedZoom ? 2 : nil, in: context)
        return context.makeImage()
    }

    private func stroke(
        _ lines: KeyPath<PhotoMapTile, CGPath>, _ color: CGColor, width: CGFloat, dash: CGFloat? = nil,
        in context: CGContext
    ) {
        draw(in: context) { tile, size in
            context.addPath(tile[keyPath: lines])
            context.setStrokeColor(color)
            context.setLineWidth(width / size)
            context.setLineDash(phase: 0, lengths: dash.map { [$0 / size, $0 / size] } ?? [])
            context.strokePath()
        }
    }

    /// Calls `body` for each tile, whose square then reaches from 0 to 1, with the length of its side in points.
    private func draw(in context: CGContext, _ body: (PhotoMapTile, CGFloat) -> Void) {
        for piece in pieces {
            context.saveGState()
            if let clip = piece.clip { context.clip(to: frame(of: clip)) }
            let frame = frame(of: piece.square)
            context.translateBy(x: frame.minX, y: frame.minY)
            context.scaleBy(x: frame.width, y: frame.width)
            body(piece.tile, frame.width)
            context.restoreGState()
        }
    }

    private func frame(of square: CGRect) -> CGRect {
        CGRect(
            x: (square.minX - area.minX) * camera.worldSize, y: (square.minY - area.minY) * camera.worldSize,
            width: square.width * camera.worldSize, height: square.height * camera.worldSize)
    }

    /// A width between two others, depending on the zoom level.
    private static func mix(_ start: CGFloat, _ end: CGFloat, from: Double, to: Double, _ zoom: Double) -> CGFloat {
        start + (end - start) * min(1, max(0, (zoom - from) / (to - from)))
    }
}
