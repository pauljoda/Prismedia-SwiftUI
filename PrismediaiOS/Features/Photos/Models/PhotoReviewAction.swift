/// Something to do with the photo that is being reviewed.
enum PhotoReviewAction: Sendable {
    case keep, skip, trash, favorite
    case rate(Int?)
    case tag(added: [String], removed: [String])
    /// Chooses a tag that is not offered.
    case addTag
    case date(LocalDateTime)
    case choosePlace
}
