import CoreGraphics
import Foundation

/// The stops of a trip joined in order.
enum PhotoRoute {
    /// Moves a longitude by whole turns around the world until it is the closest to another one.
    static func nearest(_ longitude: Double, to other: Double) -> Double {
        longitude + 360 * ((other - longitude) / 360).rounded()
    }

    /// A line through places that never takes the long way around the world.
    static func line(_ stops: [PhotoTrip.Stop]) -> [(latitude: Double, longitude: Double)] {
        stops.reduce(into: []) { line, stop in
            line.append((stop.latitude, line.last.map { nearest(stop.longitude, to: $0.longitude) } ?? stop.longitude))
        }
    }

    /// The stops as points in a box, as large as it allows.
    static func points(_ stops: [PhotoTrip.Stop], in size: CGSize, margin: CGFloat) -> [CGPoint] {
        let line = line(stops)
        guard let south = line.map(\.latitude).min(), let north = line.map(\.latitude).max(),
            let west = line.map(\.longitude).min(), let east = line.map(\.longitude).max()
        else { return [] }
        // A degree of longitude gets shorter towards the poles.
        let narrowing = cos((south + north) / 2 * .pi / 180)
        let scale = min(
            (size.width - 2 * margin) / max((east - west) * narrowing, 1e-6),
            (size.height - 2 * margin) / max(north - south, 1e-6))
        return line.map { stop in
            CGPoint(
                x: size.width / 2 + (stop.longitude - (west + east) / 2) * narrowing * scale,
                y: size.height / 2 - (stop.latitude - (south + north) / 2) * scale)
        }
    }
}
