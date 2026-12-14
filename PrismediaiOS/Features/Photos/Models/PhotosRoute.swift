/// A page that the Photos section leads to.
enum PhotosRoute: PrismediaPage, Sendable {
    case album(PhotoAlbum)
    case trip(PhotoTrip)
    /// Nil for photos without tags.
    case tag(PhotoTag?)
    case place(PhotoMapPlace, days: PhotoDayRange?)
    case review
    case reviewPage(PhotoReviewPage)

    var needsWholeDisplay: Bool { if case .reviewPage(.list) = self { true } else { false } }
}
