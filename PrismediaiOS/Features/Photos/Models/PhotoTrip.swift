import CoreLocation

/// Several days of photos far from home.
struct PhotoTrip: Decodable, Hashable, Identifiable, Sendable {
    struct Stop: Decodable, Hashable, Sendable {
        let name: String?
        let latitude: Double
        let longitude: Double
        let count: Int

        var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: latitude, longitude: longitude) }
    }

    let firstDay: LocalDay
    let lastDay: LocalDay
    let name: String
    let count: Int
    let area: PhotoArea
    let stops: [Stop]
    let covers: [EntityThumbnail]
    var albumId: UUID?
    var isDismissed: Bool
    /// Whether the person chose the name. Nil when the server cannot rename trips.
    var isRenamed: Bool?

    var id: PhotoDayRange { days }
    var days: PhotoDayRange { PhotoDayRange(first: firstDay, last: lastDay) }
}
