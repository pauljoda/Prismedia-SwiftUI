struct PhotoTownNameRequest: Encodable, Sendable {
    /// What the town is called now.
    let town: String
    let region: String?
    let country: String
    /// Nil for its original name.
    let name: String?
}
