import Foundation

/// Several days of photos far from home.
struct PhotoTrip: Decodable, Hashable, Identifiable, Sendable {
    struct Stop: Decodable, Hashable, Sendable {
        let name: String?
        let latitude: Double
        let longitude: Double
        let count: Int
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

    var id: PhotoDayRange { days }
    var days: PhotoDayRange { PhotoDayRange(first: firstDay, last: lastDay) }
}
