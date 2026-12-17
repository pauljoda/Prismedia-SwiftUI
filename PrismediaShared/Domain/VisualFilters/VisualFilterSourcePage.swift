struct VisualFilterSourcePage: Decodable, Sendable {
    let total: Int
    let items: [VisualFilterSource]
}
