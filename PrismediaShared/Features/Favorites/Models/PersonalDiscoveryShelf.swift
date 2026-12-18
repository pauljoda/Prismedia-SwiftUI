/// An account-scoped recommendation rail, with its reason supplied by the server.
struct PersonalDiscoveryShelf: Decodable, Sendable {
    let title: String
    let items: [EntityThumbnail]
}
