/// The dates and places of photos picked to be changed together.
struct PhotoSelectionSummary: Decodable, Hashable, Sendable {
    let count: Int
    let datedCount: Int
    /// Time of the earliest photo; nil when none has a date.
    let firstTakenAt: LocalDateTime?
    /// Number of photos whose date, or place, a person entered.
    let enteredDateCount: Int
    let placedCount: Int
    let enteredPlaceCount: Int
    /// Where the photos without a place were probably taken.
    let suggestion: PhotoPlaceSuggestion
}
