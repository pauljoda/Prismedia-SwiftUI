struct PhotoTripAlbumRequest: Encodable, Sendable {
    let firstDay: LocalDay
    let lastDay: LocalDay
    let title: String
}
