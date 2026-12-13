/// Photos that share one marker.
struct PhotoMapPlace: Decodable, Hashable, Sendable {
    let name: String?
    let latitude: Double
    let longitude: Double
    let area: PhotoArea
    let count: Int
    let firstDay: LocalDay?
    let lastDay: LocalDay?
    let cover: EntityThumbnail

    var days: PhotoDayRange? {
        guard let firstDay, let lastDay else { return nil }
        return PhotoDayRange(first: firstDay, last: lastDay)
    }
}
