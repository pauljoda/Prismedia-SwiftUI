import CoreGraphics
import Foundation

/// Which part of the world the map shows. Every zoom level doubles its size.
struct PhotoMapCamera: Hashable, Sendable {
    var center: PhotoMapPoint
    var zoom: Double
    /// How far the middle of the uncovered part is to the right of the middle of the screen, in points.
    var focus = 0.0

    /// Width of the world at zoom level 0, in points.
    static let tileSize = 512.0

    var worldSize: Double { Self.tileSize * exp2(zoom) }

    /// The spot around which half the world is shown to each side. Further out, places are on their other side.
    var middle: PhotoMapPoint { PhotoMapPoint(x: center.x + focus / worldSize, y: center.y) }

    /// Where a spot is on a screen with this camera at its middle.
    func position(of point: PhotoMapPoint, in size: CGSize) -> CGPoint {
        let point = point.nearest(to: middle)
        return CGPoint(
            x: size.width / 2 + (point.x - center.x) * worldSize,
            y: size.height / 2 + (point.y - center.y) * worldSize)
    }

    /// The part of the flat map that is on screen, with some more on each side.
    ///
    /// - Parameter margin: How much more, as a part of the size of the screen.
    func visible(in size: CGSize, margin: Double = 0) -> CGRect {
        let width = size.width / worldSize
        let height = size.height / worldSize
        return CGRect(x: center.x - width / 2, y: center.y - height / 2, width: width, height: height)
            .insetBy(dx: -width * margin, dy: -height * margin)
    }

    /// The visible part in degrees.
    func area(in size: CGSize, margin: Double) -> PhotoArea {
        let visible = visible(in: size, margin: margin)
        let isWholeWorld = visible.width >= 1
        return PhotoArea(
            west: isWholeWorld ? -180 : PhotoMapPoint(x: visible.minX, y: 0).longitude,
            south: max(-90, PhotoMapPoint(x: 0, y: visible.maxY).latitude),
            east: isWholeWorld ? 180 : PhotoMapPoint(x: visible.maxX, y: 0).longitude,
            north: min(90, PhotoMapPoint(x: 0, y: visible.minY).latitude))
    }

    /// Brings a whole area into a part of the screen.
    ///
    /// - Parameters:
    ///   - frame: The part of the screen that nothing covers.
    ///   - closest: How close to go at most. An area can be a single spot.
    init(fitting area: PhotoArea, in frame: CGRect, of size: CGSize, zooms: ClosedRange<Double>) {
        let northWest = PhotoMapPoint(latitude: area.north, longitude: area.west)
        let southEast = PhotoMapPoint(
            latitude: area.south, longitude: area.west > area.east ? area.east + 360 : area.east)
        let scale = min(
            frame.width / max(southEast.x - northWest.x, 1e-9), frame.height / max(southEast.y - northWest.y, 1e-9))
        zoom = min(zooms.upperBound, max(zooms.lowerBound, log2(scale / Self.tileSize)))
        center = PhotoMapPoint(x: (northWest.x + southEast.x) / 2, y: (northWest.y + southEast.y) / 2)
        // What the frame leaves free at its sides moves the middle.
        center.x -= (frame.midX - size.width / 2) / worldSize
        center.y -= (frame.midY - size.height / 2) / worldSize
    }

    init(center: PhotoMapPoint, zoom: Double) {
        self.center = center
        self.zoom = zoom
    }

    /// A camera on the way to another one. Zooming keeps one spot still, as it does under two fingers.
    func moved(to target: PhotoMapCamera, by fraction: Double) -> PhotoMapCamera {
        let zoom = zoom + (target.zoom - zoom) * fraction
        let start = exp2(-self.zoom)
        let end = exp2(-target.zoom)
        let part = abs(start - end) < start * 1e-3 ? fraction : (exp2(-zoom) - start) / (end - start)
        return PhotoMapCamera(
            center: PhotoMapPoint(
                x: center.x + (target.center.x - center.x) * part, y: center.y + (target.center.y - center.y) * part),
            zoom: zoom)
    }
}
