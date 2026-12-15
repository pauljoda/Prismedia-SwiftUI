public enum EntityNavigationIntent: Hashable, Sendable {
    case detail
    case metadata
    case playback
    /// Resolve the saved reading or listening position before presenting a book or comic.
    case resumeBook
    case audioCollection
    case editReleaseDate
}
