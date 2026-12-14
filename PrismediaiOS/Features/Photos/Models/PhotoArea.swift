/// A rectangle on the map in degrees. West is greater than east where it crosses the 180th meridian.
struct PhotoArea: Decodable, Hashable, Sendable {
    let west: Double
    let south: Double
    let east: Double
    let north: Double

    func contains(latitude: Double, longitude: Double) -> Bool {
        guard south...north ~= latitude else { return false }
        return west <= east ? west...east ~= longitude : longitude >= west || longitude <= east
    }

    var wireValue: String { "\(west),\(south),\(east),\(north)" }
}
