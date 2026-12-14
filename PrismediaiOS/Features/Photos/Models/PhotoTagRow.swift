/// A tag of picked photos and how many of them will have it.
struct PhotoTagRow: Hashable, Identifiable, Sendable {
    let name: String
    let count: Int
    /// True for every photo, false for none, nil when only some have it.
    let isOn: Bool?

    var id: String { name }
}
