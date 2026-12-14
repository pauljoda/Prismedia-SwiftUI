#if os(iOS)
    import UIKit

    /// The trips on the map as lines that join their stops.
    @MainActor
    final class PhotoMapRouteLayers {
        let layer = CALayer()
        private let edges = CAShapeLayer()
        private let lines = CAShapeLayer()
        private let stops = CAShapeLayer()
        private var routes: [[PhotoMapPoint]] = []

        private static let stopRadius: CGFloat = 4

        init() {
            for (shape, color, width) in [
                (edges, PhotoMapPalette.routeEdge, 6.0), (lines, PhotoMapPalette.route, 2.5),
            ] {
                shape.strokeColor = color
                shape.lineWidth = width
                shape.fillColor = nil
                shape.lineCap = .round
                shape.lineJoin = .round
                layer.addSublayer(shape)
            }
            stops.fillColor = PhotoMapPalette.stop
            stops.strokeColor = PhotoMapPalette.routeEdge
            stops.lineWidth = 2
            layer.addSublayer(stops)
        }

        func show(_ trips: [PhotoTrip]) {
            routes = trips.map { trip in
                PhotoRoute.line(trip.stops).map { stop in
                    // A line that goes around the world keeps going beyond its edge.
                    PhotoMapPoint(latitude: stop.latitude, longitude: stop.longitude)
                }
            }
        }

        func move(_ camera: PhotoMapCamera, size: CGSize) {
            let line = CGMutablePath()
            let dots = CGMutablePath()
            for route in routes {
                guard let west = route.map(\.x).min(), let east = route.map(\.x).max() else { continue }
                let shift = (camera.middle.x - (west + east) / 2).rounded()
                let points = route.map { stop in
                    CGPoint(
                        x: size.width / 2 + (stop.x + shift - camera.center.x) * camera.worldSize,
                        y: size.height / 2 + (stop.y - camera.center.y) * camera.worldSize)
                }
                if points.count > 1 { line.addLines(between: points) }
                for point in points {
                    dots.addEllipse(
                        in: CGRect(origin: point, size: .zero).insetBy(dx: -Self.stopRadius, dy: -Self.stopRadius))
                }
            }
            edges.path = line
            lines.path = line
            stops.path = dots
        }
    }
#endif
