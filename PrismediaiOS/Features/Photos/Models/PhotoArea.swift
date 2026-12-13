/// A rectangle on the map in degrees. West is greater than east where it crosses the 180th meridian.
struct PhotoArea: Decodable, Hashable, Sendable {
    let west: Double
    let south: Double
    let east: Double
    let north: Double

    var wireValue: String { "\(west),\(south),\(east),\(north)" }
}
