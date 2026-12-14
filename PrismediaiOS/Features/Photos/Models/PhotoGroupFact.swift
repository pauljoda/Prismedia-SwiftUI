/// Something that helps to choose between the photos of a group.
struct PhotoGroupFact: Hashable, Identifiable, Sendable {
    let title: String
    let value: String
    /// Whether no photo of the group does better while another one does worse.
    var isBest = false

    var id: String { title }
}
