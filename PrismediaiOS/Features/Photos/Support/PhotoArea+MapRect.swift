import MapKit

extension PhotoArea {
    /// The part of the world in a rectangle of the map, which may reach beyond the map's edge.
    init(_ rect: MKMapRect) {
        let world = MKMapRect.world
        func latitude(_ y: Double) -> Double {
            MKMapPoint(x: 0, y: min(world.maxY, max(world.minY, y))).coordinate.latitude
        }
        func longitude(_ x: Double) -> Double {
            let turns = x / world.width
            return (turns - turns.rounded(.down)) * 360 - 180
        }
        let isWholeWorld = rect.width >= world.width
        self.init(
            west: isWholeWorld ? -180 : longitude(rect.minX), south: latitude(rect.maxY),
            east: isWholeWorld ? 180 : longitude(rect.maxX), north: latitude(rect.minY))
    }

    /// The area on the map. One that crosses the 180th meridian reaches beyond the map's edge.
    var mapRect: MKMapRect {
        let northWest = MKMapPoint(CLLocationCoordinate2D(latitude: north, longitude: west))
        let southEast = MKMapPoint(CLLocationCoordinate2D(latitude: south, longitude: east))
        let east = southEast.x < northWest.x ? southEast.x + MKMapRect.world.width : southEast.x
        return MKMapRect(x: northWest.x, y: northWest.y, width: east - northWest.x, height: southEast.y - northWest.y)
    }
}
