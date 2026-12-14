#if DEBUG
    import Foundation

    /// Answers for the server in previews. Changes are accepted and forgotten.
    struct PhotosPreviewService: PhotosServicing {
        private typealias Library = PhotosPreviewLibrary

        var scenario = PhotosPreviewScenario.content

        private func answer<Value: Sendable>(_ value: Value, empty: Value) async throws -> Value {
            switch scenario {
            case .content: return value
            case .empty: return empty
            case .failure: throw URLError(.cannotConnectToHost)
            case .loading:
                try await Task.sleep(for: .seconds(3_600))
                return empty
            }
        }

        // MARK: - Timeline

        func timeline(_ filters: PhotoFilters) async throws -> PhotoTimeline {
            try await answer(Library.timeline, empty: PhotoTimeline(PhotoTimelineResponse(days: [])))
        }

        func photos(_ filters: PhotoFilters, offset: Int, limit: Int) async throws -> PhotoPage {
            try await page(Array(Library.photos.dropFirst(offset).prefix(limit)), of: Library.photos.count)
        }

        func covers(_ filters: PhotoFilters, days: [LocalDay]) async throws -> [LocalDay: EntityThumbnail] {
            let covers = Library.timeline.days.compactMap { day in day.date.map { ($0, Library.photos[day.start]) } }
            return try await answer(
                Dictionary(uniqueKeysWithValues: covers.filter { days.contains($0.0) }), empty: [:])
        }

        func libraries() async throws -> [PhotoLibrary] { try await answer(Library.libraries, empty: []) }

        private func page(_ photos: [EntityThumbnail], of total: Int) async throws -> PhotoPage {
            try await answer(PhotoPage(items: photos, totalCount: total), empty: PhotoPage(items: [], totalCount: 0))
        }

        // MARK: - Albums

        func albums() async throws -> [PhotoAlbum] { try await answer(Library.albums, empty: []) }
        func album(_ id: UUID) async throws -> PhotoAlbum {
            try await answer(Library.albums.first { $0.id == id } ?? Library.albums[0], empty: Library.albums[2])
        }
        func refreshAlbum(_ id: UUID) async throws -> Bool { false }
        func createAlbum(named title: String) async throws -> UUID { Library.albums[0].id }
        func draft(of albumID: UUID) async throws -> PhotoAlbumDraft {
            var draft = PhotoAlbumDraft(id: albumID, title: "Coast")
            draft.rules.rules = [
                .condition(PhotoRuleCondition(.tags, .isAny, .texts(["hiking", "rain"]))),
                .condition(PhotoRuleCondition(.takenAt)),
            ]
            return try await answer(draft, empty: PhotoAlbumDraft())
        }
        func save(_ draft: PhotoAlbumDraft) async throws -> UUID { Library.albums[1].id }
        func matches(of rules: PhotoRuleGroup) async throws -> PhotoRuleMatches {
            try await answer(
                PhotoRuleMatches(total: 120, sample: Library.photos.prefix(8).map { .init(entity: $0) }),
                empty: PhotoRuleMatches(total: 0, sample: []))
        }
        func people(matching query: String) async throws -> [String] {
            try await answer(["Ana", "Ben", "Carla"].filter { query.isEmpty || $0.hasPrefix(query) }, empty: [])
        }
        func renameAlbum(_ album: PhotoAlbum, to title: String) async throws {}
        func deleteAlbum(_ id: UUID) async throws {}
        func addPhotos(_ photoIDs: [UUID], to albumID: UUID) async throws {}
        func removePhotos(_ photoIDs: [UUID], from albumID: UUID) async throws {}
        func trips() async throws -> [PhotoTrip] { try await answer(Library.trips, empty: []) }
        func createAlbum(from trip: PhotoTrip, named title: String) async throws -> UUID { Library.albums[0].id }
        func rename(_ trip: PhotoTrip, to name: String?) async throws {}
        func setDismissed(_ isDismissed: Bool, trip: PhotoTrip) async throws {}

        // MARK: - Editing

        func tags(_ filters: PhotoFilters) async throws -> PhotoTagSummary {
            try await answer(
                PhotoTagSummary(tags: Library.tags, untaggedCount: 701, totalCount: 1_954),
                empty: PhotoTagSummary(tags: [], untaggedCount: 0, totalCount: 0))
        }
        func tags(of photoIDs: [UUID]) async throws -> PhotoTagSummary {
            let tags = [
                PhotoTag(id: Library.tags[0].id, name: Library.tags[0].name, count: photoIDs.count),
                PhotoTag(id: Library.tags[2].id, name: Library.tags[2].name, count: 1),
            ]
            return try await answer(
                PhotoTagSummary(tags: tags, untaggedCount: 0, totalCount: photoIDs.count),
                empty: PhotoTagSummary(tags: [], untaggedCount: photoIDs.count, totalCount: photoIDs.count))
        }
        func updateTags(of photoIDs: [UUID], adding added: [String], removing removed: [String]) async throws {}
        func rate(_ photoIDs: [UUID], _ rating: Int?) async throws {}
        func setFavorite(_ isFavorite: Bool, photoIDs: [UUID]) async throws {}
        func setNsfw(_ isNsfw: Bool, photoIDs: [UUID]) async throws {}
        func describe(_ photoIDs: [UUID], movedBy minutes: Int) async throws -> PhotoSelectionSummary {
            let summary = PhotoSelectionSummary(
                count: photoIDs.count, datedCount: photoIDs.count, firstTakenAt: LocalDateTime("2026-12-12T09:14:00"),
                enteredDateCount: 0, placedCount: 1, enteredPlaceCount: 0,
                suggestion: PhotoPlaceSuggestion(place: Library.towns[0], minutesApart: 12))
            return try await answer(summary, empty: summary)
        }
        func moveDates(of photoIDs: [UUID], from first: LocalDateTime, by minutes: Int) async throws -> Bool { true }
        func setDate(of photoIDs: [UUID], to takenAt: LocalDateTime?) async throws {}
        func setPlace(of photoIDs: [UUID], to place: PhotoPlace?, onlyMissing: Bool) async throws {}
        func suggestPlace(for photoID: UUID) async throws -> PhotoPlaceSuggestion {
            try await answer(
                PhotoPlaceSuggestion(place: Library.towns[0], minutesApart: 12),
                empty: PhotoPlaceSuggestion(place: nil, minutesApart: nil))
        }
        func places(matching query: String) async throws -> [PhotoPlace] { try await answer(Library.towns, empty: []) }
        func downloadOriginals(_ photos: [EntityThumbnail]) async throws -> [URL] { [] }
        func deletePhoto(_ id: UUID) async throws { _ = try await answer(id, empty: id) }

        // MARK: - Map

        func mapOverview(_ filters: PhotoFilters) async throws -> PhotoMapOverview {
            try await answer(
                Library.overview, empty: PhotoMapOverview(area: nil, placedCount: 0, unplacedCount: 0, days: []))
        }
        func mapPlaces(_ filters: PhotoFilters, zoom: Int, in view: PhotoArea) async throws -> [PhotoMapPlace] {
            // Porto only has room beside Lisbon closer in.
            try await answer(Library.places.filter { zoom > 4 || $0.name != "Porto" }, empty: [])
        }
        func rename(_ town: PhotoTown, to name: String?) async throws {}

        // MARK: - Review

        func reviewCounts(excluding excluded: [UUID]) async throws -> PhotoReviewCounts {
            try await answer(Library.counts, empty: PhotoReviewCounts())
        }
        func photos(_ photoIDs: [UUID]) async throws -> [EntityThumbnail] {
            try await answer(Library.photos.filter { photoIDs.contains($0.id) }, empty: [])
        }
        func photosToReview(
            _ list: PhotoReviewList, excluding excluded: [UUID], limit: Int
        ) async throws -> PhotoPage {
            let photos = Library.photos.filter { !excluded.contains($0.id) }
            return try await page(Array(photos.prefix(limit)), of: photos.count)
        }
        func groupsToReview(
            _ list: PhotoReviewList, excluding excluded: [UUID], limit: Int
        ) async throws -> PhotoGroupsResponse {
            try await answer(
                PhotoGroupsResponse(
                    groups: Library.groups.map { .init(photos: $0.members) }, totalCount: Library.groups.count),
                empty: PhotoGroupsResponse(groups: [], totalCount: 0))
        }
        func setKept(_ isKept: Bool, photoIDs: [UUID]) async throws {}
        func markNew(_ photoIDs: [UUID]) async throws {}
        func setCompared(_ isCompared: Bool, photoIDs: [UUID]) async throws {}
        func organizeNewPhotos(excluding excluded: [UUID]) async throws {}
    }
#endif
