import CoreLocation

/// Photos that share one marker.
struct PhotoMapPlace: Decodable, Hashable, Identifiable, Sendable {
    let name: String?
    let latitude: Double
    let longitude: Double
    let area: PhotoArea
    let count: Int
    let firstDay: LocalDay?
    let lastDay: LocalDay?
    let cover: EntityThumbnail
    /// The town that the name comes from. Nil when it names a wider area, or the server cannot rename towns.
    var town: PhotoTown?

    var id: String { "\(cover.id) \(latitude) \(longitude)" }

    var title: String { name ?? String(localized: "Unknown Place") }

    var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: latitude, longitude: longitude) }

    /// Whether both show some of the same photos, which are split up or merged at other zoom levels.
    func overlaps(_ other: PhotoMapPlace) -> Bool {
        area.contains(latitude: other.latitude, longitude: other.longitude)
            || other.area.contains(latitude: latitude, longitude: longitude)
    }

    var days: PhotoDayRange? {
        guard let firstDay, let lastDay else { return nil }
        return PhotoDayRange(first: firstDay, last: lastDay)
    }
}
