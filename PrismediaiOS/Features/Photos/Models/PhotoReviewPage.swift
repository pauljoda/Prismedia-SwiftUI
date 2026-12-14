/// A part of the Review section.
enum PhotoReviewPage: Hashable, Sendable {
    case list(PhotoReviewList)
    /// Photos that were marked for deletion.
    case trash
}
