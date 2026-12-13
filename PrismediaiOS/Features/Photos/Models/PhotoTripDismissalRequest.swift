struct PhotoTripDismissalRequest: Encodable, Sendable {
    let firstDay: LocalDay
    let lastDay: LocalDay
    let dismissed: Bool
}
