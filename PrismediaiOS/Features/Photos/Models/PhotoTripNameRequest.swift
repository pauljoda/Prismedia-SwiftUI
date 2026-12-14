struct PhotoTripNameRequest: Encodable, Sendable {
    let firstDay: LocalDay
    let lastDay: LocalDay
    /// Nil for the name made from the places visited.
    let name: String?
}
