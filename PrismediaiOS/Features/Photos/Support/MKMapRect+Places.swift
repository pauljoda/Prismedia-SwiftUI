import MapKit

extension MKMapRect {
    /// A part of the map for a world that does not fit on the screen: the place with the most photos, and as many
    /// other places as a size has room for.
    init?(around places: [PhotoMapPlace], within size: MKMapSize) {
        let places = places.sorted { $0.count > $1.count }
        guard let first = places.first.map({ MKMapPoint($0.coordinate) }) else { return nil }
        var (west, east, north, south) = (first.x, first.x, first.y, first.y)
        for place in places.dropFirst() {
            var point = MKMapPoint(place.coordinate)
            // Goes the shorter way around the world.
            point.x += (((west + east) / 2 - point.x) / Self.world.width).rounded() * Self.world.width
            let (newWest, newEast) = (min(west, point.x), max(east, point.x))
            let (newNorth, newSouth) = (min(north, point.y), max(south, point.y))
            guard newEast - newWest <= size.width, newSouth - newNorth <= size.height else { continue }
            (west, east, north, south) = (newWest, newEast, newNorth, newSouth)
        }
        self.init(x: west, y: north, width: east - west, height: south - north)
    }
}
