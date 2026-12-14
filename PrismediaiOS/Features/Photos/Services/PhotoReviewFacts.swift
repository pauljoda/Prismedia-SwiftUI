import Foundation
import Observation

/// What is known about the photos of a review, loaded a little ahead.
@Observable
@MainActor
final class PhotoReviewFacts {
    /// Tags offered for a single tap.
    private static let quickTagLimit = 9

    private(set) var quickTags: [String] = []
    private(set) var details: [UUID: EntityDetail] = [:]
    private(set) var tags: [UUID: [String]] = [:]
    /// Guesses for photos without a place. One without a place says that there is nothing to go by.
    private(set) var suggestions: [UUID: PhotoPlaceSuggestion] = [:]
    private var loading: Set<UUID> = []
    private let photos: PhotosDependencies

    init(photos: PhotosDependencies) {
        self.photos = photos
    }

    func loadQuickTags() async {
        // Without suggestions, tags can still be typed.
        guard quickTags.isEmpty, let summary = try? await photos.service.tags(PhotoFilters()) else { return }
        quickTags = summary.tags.sorted { $0.count > $1.count }.prefix(Self.quickTagLimit).map(\.name)
    }

    /// - Parameter suggestsPlace: Whether to look for another photo taken at nearly the same time.
    func load(_ photo: EntityThumbnail, suggestsPlace: Bool) async {
        guard loading.insert(photo.id).inserted else { return }
        async let detail = photos.detail.detailLoader.loadEntity(id: photo.id)
        async let tags = photos.service.tags(of: [photo.id])
        async let suggestion = suggestsPlace ? photos.service.suggestPlace(for: photo.id) : nil
        if let detail = try? await detail { details[photo.id] = detail }
        if let tags = try? await tags { self.tags[photo.id] = tags.tags.map(\.name) }
        // A guess that failed to load counts as none, since a place can be chosen without it.
        if suggestsPlace {
            suggestions[photo.id] =
                (try? await suggestion) ?? PhotoPlaceSuggestion(place: nil, minutesApart: nil)
        }
        // What is missing is tried again the next time the photo is shown.
        if details[photo.id] == nil || self.tags[photo.id] == nil { loading.remove(photo.id) }
    }

    /// Adds and removes tags of a photo. They show at once and are taken back if they could not be saved.
    func changeTags(of photoID: UUID, adding added: [String], removing removed: [String]) async throws {
        guard let before = tags[photoID] else { return }
        tags[photoID] = before.filter { !removed.contains($0) } + added.filter { !before.contains($0) }
        do {
            try await photos.service.updateTags(of: [photoID], adding: added, removing: removed)
        } catch {
            tags[photoID] = before
            throw error
        }
    }
}
