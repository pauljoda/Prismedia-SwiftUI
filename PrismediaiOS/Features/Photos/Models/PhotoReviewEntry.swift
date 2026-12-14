/// A photo in a review, with what was decided about it in this visit.
struct PhotoReviewEntry: Hashable, Sendable {
    enum Decision: Hashable, Sendable {
        case kept, skipped, trashed
    }

    var photo: EntityThumbnail
    var decision: Decision?
}
