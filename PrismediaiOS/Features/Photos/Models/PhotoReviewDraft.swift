/// What is being entered for the photo under review, and what was entered before.
struct PhotoReviewDraft {
    /// The date chosen for the photo, until then the one of its file.
    var date: LocalDateTime?
    var lastDate: LocalDateTime?
    var place: PhotoPlace?
    var lastPlace: PhotoPlace?
    /// Tags of the photo before.
    var lastTags: [String] = []

    /// Whatever was chosen belongs to the photo it was chosen for.
    mutating func clear() {
        date = nil
        place = nil
    }
}
