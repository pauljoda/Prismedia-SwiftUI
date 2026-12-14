import Foundation

/// A spot on the flat map, where the whole world is one unit wide and high. North is up at zero.
struct PhotoMapPoint: Hashable, Sendable {
    /// Beyond 0 to 1 it is the same world again, which lets the map go around.
    var x: Double
    var y: Double

    /// The map is square, so it ends a little before the poles.
    private static let limit = 85.051_128_78

    init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }

    init(latitude: Double, longitude: Double) {
        let sine = sin(min(Self.limit, max(-Self.limit, latitude)) * .pi / 180)
        x = (longitude + 180) / 360
        y = 0.5 - log((1 + sine) / (1 - sine)) / (4 * .pi)
    }

    var latitude: Double { atan(sinh(.pi * (1 - 2 * y))) * 180 / .pi }

    /// From -180 to 180.
    var longitude: Double { (x - x.rounded(.down)) * 360 - 180 }

    /// The same spot in the world that is closest to another one.
    func nearest(to other: PhotoMapPoint) -> PhotoMapPoint {
        PhotoMapPoint(x: x + (other.x - x).rounded(), y: y)
    }
}
