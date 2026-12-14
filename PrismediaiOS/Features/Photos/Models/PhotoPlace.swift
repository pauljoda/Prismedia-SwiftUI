/// A location with its name.
struct PhotoPlace: Decodable, Hashable, Sendable {
    let name: String?
    /// Region and country.
    let area: String
    let latitude: Double
    let longitude: Double

    /// The whole name. A town that shares its region's name is written once.
    var label: String {
        guard let name, area != name, !area.hasPrefix("\(name), ") else { return area }
        return area.isEmpty ? name : "\(name), \(area)"
    }
}
