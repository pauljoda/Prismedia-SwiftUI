/// A photo under review, with what is known about it and what is being entered for it.
struct PhotoReviewSubject {
    let photo: EntityThumbnail
    let detail: EntityDetail?
    /// Tags of the photo, or nil until they are known.
    let tags: [String]?
    /// The tags used most.
    let quickTags: [String]
    /// Tags of the photo before.
    let repeatedTags: [String]
    let setsDate: Bool
    let date: LocalDateTime
    let setsPlace: Bool
    let place: PhotoPlace?
    /// Whether nobody chose the place yet.
    let isPlaceSuggested: Bool
    /// How far the photo is from the one that its place comes from.
    let minutesApart: Int?
    let canKeep: Bool

    var facts: PhotoFacts? { detail?.capability(EntityPhotoMetadataCapability.self).map(PhotoFacts.init) }

    /// When the photo was taken. A date that is still being chosen is not shown as a fact.
    var takenAt: LocalDateTime? { setsDate ? nil : facts?.photo.takenAt }
}
