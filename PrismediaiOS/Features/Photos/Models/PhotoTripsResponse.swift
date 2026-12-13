struct PhotoTripsResponse: Decodable, Sendable {
    let trips: [PhotoTrip]
}
