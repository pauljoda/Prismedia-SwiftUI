/// A location with its name.
struct PhotoPlace: Decodable, Hashable, Sendable {
    let name: String?
    /// Region and country.
    let area: String
    let latitude: Double
    let longitude: Double

    var label: String { [name, area].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", ") }
}
