/// A town as it is called on the server.
struct PhotoTown: Decodable, Hashable, Sendable {
    let name: String
    let region: String?
    let country: String
    /// Whether an administrator gave it this name.
    let isRenamed: Bool
}
