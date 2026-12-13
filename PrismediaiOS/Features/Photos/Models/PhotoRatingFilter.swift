/// Which ratings to show.
enum PhotoRatingFilter: Hashable, Sendable {
    case any
    case atLeast(Int)
    case unrated
}
