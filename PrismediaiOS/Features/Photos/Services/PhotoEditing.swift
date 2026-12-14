import Foundation

/// Changes what is recorded about photos. Their files stay as they are, apart from ``deletePhoto(_:)``.
protocol PhotoEditing: Sendable {
    func tags(_ filters: PhotoFilters) async throws -> PhotoTagSummary
    func tags(of photoIDs: [UUID]) async throws -> PhotoTagSummary
    /// Adds and removes tags by name. Other tags on the photos stay.
    func updateTags(of photoIDs: [UUID], adding added: [String], removing removed: [String]) async throws
    /// Rates photos from 1 to 5, or takes the person's ratings back.
    func rate(_ photoIDs: [UUID], _ rating: Int?) async throws
    func setFavorite(_ isFavorite: Bool, photoIDs: [UUID]) async throws
    func setNsfw(_ isNsfw: Bool, photoIDs: [UUID]) async throws
    /// Describes photos picked to be changed together, with a place that fits their dates once moved.
    func describe(_ photoIDs: [UUID], movedBy minutes: Int) async throws -> PhotoSelectionSummary
    /// Moves the dates of photos by the same amount.
    ///
    /// - Parameter first: Time of the earliest photo, from which the move was worked out. Nothing moves when
    ///   it is out of date, so trying again never moves photos twice.
    /// - Returns: Whether the photos still had those dates.
    func moveDates(of photoIDs: [UUID], from first: LocalDateTime, by minutes: Int) async throws -> Bool
    /// Sets when photos were taken, or goes back to what their files say.
    func setDate(of photoIDs: [UUID], to takenAt: LocalDateTime?) async throws
    /// Sets where photos were taken, or goes back to what their files say.
    func setPlace(of photoIDs: [UUID], to place: PhotoPlace?, onlyMissing: Bool) async throws
    func suggestPlace(for photoID: UUID) async throws -> PhotoPlaceSuggestion
    /// Finds towns by name, the best match first.
    func places(matching query: String) async throws -> [PhotoPlace]
    /// Downloads the original files of photos into a new temporary folder.
    func downloadOriginals(_ photos: [EntityThumbnail]) async throws -> [URL]
    /// Deletes a photo and its file. This cannot be undone.
    func deletePhoto(_ id: UUID) async throws
}
