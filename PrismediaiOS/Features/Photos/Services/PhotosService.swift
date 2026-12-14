import Foundation
import UniformTypeIdentifiers

/// The photo calls of a Prismedia server.
struct PhotosService: PhotosServicing {
    let client: PrismediaAPIClient

    static let path = "/api/photos"
    private static let placesPath = "/api/places"
    /// Most photos the server changes in one request.
    private static let updateLimit = 1000
    /// Photos per request when the server reads their files again, or changes tags, which takes longer.
    private static let slowUpdateLimit = 200

    var visibility: URLQueryItem {
        URLQueryItem(name: "hideNsfw", value: client.allowsNsfwContent ? "false" : "true")
    }

    func get<T: Decodable>(_ type: T.Type, _ endpoint: String, _ items: [URLQueryItem] = []) async throws -> T {
        try await client.send(type, path: Self.path + endpoint, queryItems: items + [visibility])
    }

    func post<T: Decodable>(_ type: T.Type, _ endpoint: String, _ body: some Encodable) async throws -> T {
        try await client.send(type, path: Self.path + endpoint, method: "POST", queryItems: [visibility], body: body)
    }

    /// Sends a change to photos in as many requests as it takes.
    private func update(
        _ endpoint: String, _ photoIDs: [UUID], limit: Int = updateLimit, body: ([UUID]) -> some Encodable
    ) async throws {
        for batch in photoIDs.batches(of: limit) {
            _ = try await post(PhotosUpdatedResponse.self, endpoint, body(batch))
        }
    }

    // MARK: - Timeline

    func timeline(_ filters: PhotoFilters) async throws -> PhotoTimeline {
        PhotoTimeline(try await get(PhotoTimelineResponse.self, "/timeline", filters.queryItems))
    }

    func photos(_ filters: PhotoFilters, offset: Int, limit: Int) async throws -> PhotoPage {
        let position = [
            URLQueryItem(name: "offset", value: String(offset)), URLQueryItem(name: "limit", value: String(limit)),
        ]
        return try await get(PhotoPage.self, "", filters.queryItems + position)
    }

    func covers(_ filters: PhotoFilters, days: [LocalDay]) async throws -> [LocalDay: EntityThumbnail] {
        let item = URLQueryItem(name: "days", value: days.map(\.wireValue).joined(separator: ","))
        let response = try await get(PhotoDayCovers.self, "/covers", filters.queryItems + [item])
        return Dictionary(response.covers.map { ($0.date, $0.photo) }) { first, _ in first }
    }

    func libraries() async throws -> [PhotoLibrary] {
        try await client.send([PhotoLibrary].self, path: "/api/libraries/accessible")
            .filter { $0.scanImages && (client.allowsNsfwContent || !$0.isNsfw) }
    }

    // MARK: - Albums

    func albums() async throws -> [PhotoAlbum] {
        try await get(PhotoAlbumsResponse.self, "/albums").albums
    }

    func album(_ id: UUID) async throws -> PhotoAlbum {
        try await get(PhotoAlbum.self, "/albums/\(id.uuidString.lowercased())")
    }

    func refreshAlbum(_ id: UUID) async throws -> Bool {
        try await client.send(
            PhotoAlbumRefreshResponse.self, path: Self.collectionPath(id) + "/refresh", method: "POST"
        ).changed
    }

    func createAlbum(named title: String) async throws -> UUID {
        try await client.createCollection(title: title, description: nil, isNsfw: false, isShared: false).id
    }

    func draft(of albumID: UUID) async throws -> PhotoAlbumDraft {
        let detail = try await client.fetchEntity(id: albumID)
        guard let settings = detail.capability(EntityCollectionConfigurationCapability.self) else {
            throw PrismediaAPIError.invalidResponse
        }
        return PhotoAlbumDraft(
            id: albumID,
            title: detail.title,
            rules: try settings.ruleTreeJSON.map { try JSONDecoder().decode(PhotoRuleGroup.self, from: Data($0.utf8)) }
                ?? PhotoRuleGroup(),
            isShared: settings.isShared,
            description: detail.capability(EntityDescriptionCapability.self)?.value,
            mode: CollectionMode(rawValue: settings.mode),
            coverMode: settings.coverMode,
            coverItemID: detail.selectedCoverEntityID,
            isNsfw: detail.capability(EntityFlagsCapability.self)?.isNsfw ?? false)
    }

    func save(_ draft: PhotoAlbumDraft) async throws -> UUID {
        try await client.send(
            EntityDetail.self,
            path: draft.id.map(Self.collectionPath) ?? "/api/collections",
            method: draft.id == nil ? "POST" : "PUT",
            body: CollectionWriteRequest(
                title: draft.title.trimmingCharacters(in: .whitespacesAndNewlines),
                description: draft.description,
                mode: draft.mode,
                ruleTreeJson: try PhotoRuleJSON.text(draft.rules),
                coverMode: draft.coverMode,
                coverItemId: draft.coverItemID,
                isNsfw: draft.isNsfw,
                isShared: draft.isShared)
        ).id
    }

    func matches(of rules: PhotoRuleGroup) async throws -> PhotoRuleMatches {
        try await client.send(
            PhotoRuleMatches.self, path: "/api/collections/preview-rules", method: "POST", queryItems: [visibility],
            body: PhotoRuleMatchesRequest(ruleTreeJson: try PhotoRuleJSON.text(rules)))
    }

    func people(matching query: String) async throws -> [String] {
        try await client.listEntities(
            EntityListQuery(kind: .person), search: query.isEmpty ? nil : query
        ).items.map(\.title)
    }

    func renameAlbum(_ album: PhotoAlbum, to title: String) async throws {
        _ = try await client.updateEntityMetadata(
            id: album.id,
            kind: .collection,
            request: EntityDetailMetadataUpdateRequest(
                fields: ["title"], patch: EntityDetailMetadataPatch(title: title)))
    }

    func deleteAlbum(_ id: UUID) async throws {
        try await client.sendExpectingNoContent(path: Self.collectionPath(id), method: "DELETE")
    }

    func addPhotos(_ photoIDs: [UUID], to albumID: UUID) async throws {
        for batch in photoIDs.batches(of: Self.updateLimit) {
            let items = batch.map { CollectionEntityReference(entityType: .image, entityID: $0) }
            try await client.addToCollection(collectionID: albumID, items: items)
        }
    }

    func removePhotos(_ photoIDs: [UUID], from albumID: UUID) async throws {
        for batch in photoIDs.batches(of: Self.updateLimit) {
            try await client.sendExpectingNoContent(
                path: Self.collectionPath(albumID) + "/items/remove",
                method: "POST",
                body: PhotoAlbumRemovalRequest(entityIds: batch))
        }
    }

    func trips() async throws -> [PhotoTrip] {
        try await get(PhotoTripsResponse.self, "/trips").trips
    }

    func createAlbum(from trip: PhotoTrip, named title: String) async throws -> UUID {
        let body = PhotoTripAlbumRequest(firstDay: trip.firstDay, lastDay: trip.lastDay, title: title)
        return try await post(PhotoTripAlbumResponse.self, "/trips/album", body).albumId
    }

    func rename(_ trip: PhotoTrip, to name: String?) async throws {
        try await client.sendExpectingNoContent(
            path: Self.path + "/trips/name",
            method: "POST",
            body: PhotoTripNameRequest(firstDay: trip.firstDay, lastDay: trip.lastDay, name: name))
    }

    func setDismissed(_ isDismissed: Bool, trip: PhotoTrip) async throws {
        try await client.sendExpectingNoContent(
            path: Self.path + "/trips/dismissal",
            method: "POST",
            body: PhotoTripDismissalRequest(firstDay: trip.firstDay, lastDay: trip.lastDay, dismissed: isDismissed))
    }

    private static func collectionPath(_ id: UUID) -> String { "/api/collections/\(id.uuidString.lowercased())" }

    // MARK: - Editing

    func tags(_ filters: PhotoFilters) async throws -> PhotoTagSummary {
        try await get(PhotoTagSummary.self, "/tags", filters.queryItems)
    }

    func tags(of photoIDs: [UUID]) async throws -> PhotoTagSummary {
        try await post(PhotoTagSummary.self, "/tags/selection", PhotoIDsRequest(photoIds: photoIDs))
    }

    func updateTags(of photoIDs: [UUID], adding added: [String], removing removed: [String]) async throws {
        for batch in photoIDs.batches(of: Self.slowUpdateLimit) {
            _ = try await post(
                PhotoTagsUpdateResponse.self, "/tags",
                PhotoTagsUpdateRequest(photoIds: batch, add: added, remove: removed))
        }
    }

    func rate(_ photoIDs: [UUID], _ rating: Int?) async throws {
        try await update("/rating", photoIDs) { PhotoRatingRequest(photoIds: $0, value: rating) }
    }

    func setFavorite(_ isFavorite: Bool, photoIDs: [UUID]) async throws {
        try await setFlags(of: photoIDs, isFavorite: isFavorite)
    }

    func setNsfw(_ isNsfw: Bool, photoIDs: [UUID]) async throws {
        try await setFlags(of: photoIDs, isNsfw: isNsfw)
    }

    /// The server changes the flags of one photo per request, so a few run at a time.
    private func setFlags(
        of photoIDs: [UUID], isFavorite: Bool? = nil, isNsfw: Bool? = nil, isOrganized: Bool? = nil
    ) async throws {
        for batch in photoIDs.batches(of: 6) {
            try await withThrowingTaskGroup { group in
                for id in batch {
                    group.addTask {
                        _ = try await client.updateEntityFlags(
                            id: id, isFavorite: isFavorite, isNsfw: isNsfw, isOrganized: isOrganized)
                    }
                }
                try await group.waitForAll()
            }
        }
    }

    func describe(_ photoIDs: [UUID], movedBy minutes: Int) async throws -> PhotoSelectionSummary {
        try await post(
            PhotoSelectionSummary.self, "/review/selection",
            PhotoSelectionRequest(photoIds: photoIDs, shiftMinutes: minutes))
    }

    func moveDates(of photoIDs: [UUID], from first: LocalDateTime, by minutes: Int) async throws -> Bool {
        do {
            _ = try await post(
                PhotosUpdatedResponse.self, "/review/date/shift",
                PhotoDateShiftRequest(photoIds: photoIDs, firstTakenAt: first, minutes: minutes))
            return true
        } catch PrismediaAPIError.httpStatus(_, let problem)
            where problem?.code == PrismediaContractCodes.ProblemCode.photoDatesChanged
        {
            return false
        }
    }

    func setDate(of photoIDs: [UUID], to takenAt: LocalDateTime?) async throws {
        let limit = takenAt == nil ? Self.slowUpdateLimit : Self.updateLimit
        try await update("/review/date", photoIDs, limit: limit) { PhotoDateRequest(photoIds: $0, takenAt: takenAt) }
    }

    func setPlace(of photoIDs: [UUID], to place: PhotoPlace?, onlyMissing: Bool) async throws {
        let limit = place == nil ? Self.slowUpdateLimit : Self.updateLimit
        try await update("/review/place", photoIDs, limit: limit) {
            PhotoPlaceRequest(
                photoIds: $0, latitude: place?.latitude, longitude: place?.longitude, onlyMissing: onlyMissing)
        }
    }

    func suggestPlace(for photoID: UUID) async throws -> PhotoPlaceSuggestion {
        try await get(PhotoPlaceSuggestion.self, "/review/place-suggestion/\(photoID.uuidString.lowercased())")
    }

    func places(matching query: String) async throws -> [PhotoPlace] {
        try await client.send(
            PhotoPlacesResponse.self, path: Self.placesPath, queryItems: [URLQueryItem(name: "query", value: query)]
        ).places
    }

    func downloadOriginals(_ photos: [EntityThumbnail]) async throws -> [URL] {
        let folder = URL.temporaryDirectory.appending(path: "Photos-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var files: [URL] = []
        for photo in photos {
            let path = "/api/entities/\(photo.id.uuidString.lowercased())/files/source"
            guard let url = client.tokenAuthenticatedURL(for: path) else { throw PrismediaAPIError.invalidURL(path) }
            let (download, response) = try await URLSession.shared.download(from: url)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            let type = response.mimeType.flatMap { UTType(mimeType: $0) } ?? .jpeg
            let name = photo.title.replacing("/", with: "-")
            // Photos in different folders often share a name.
            var file = folder.appending(path: name).appendingPathExtension(for: type)
            if FileManager.default.fileExists(atPath: file.path) {
                file = folder.appending(path: "\(name)-\(files.count + 1)").appendingPathExtension(for: type)
            }
            try FileManager.default.moveItem(at: download, to: file)
            files.append(file)
        }
        return files
    }

    func deletePhoto(_ id: UUID) async throws {
        _ = try await client.deleteEntityFiles(id: id)
    }

    // MARK: - Map

    func mapOverview(_ filters: PhotoFilters) async throws -> PhotoMapOverview {
        try await get(PhotoMapOverview.self, "/map", filters.queryItems)
    }

    func mapPlaces(_ filters: PhotoFilters, zoom: Int, in view: PhotoArea) async throws -> [PhotoMapPlace] {
        let items = [
            URLQueryItem(name: "zoom", value: String(zoom)), URLQueryItem(name: "view", value: view.wireValue),
        ]
        return try await get(PhotoMapPlacesResponse.self, "/map/places", filters.queryItems + items).places
    }

    func rename(_ town: PhotoTown, to name: String?) async throws {
        try await client.sendExpectingNoContent(
            path: Self.placesPath + "/name",
            method: "POST",
            body: PhotoTownNameRequest(town: town.name, region: town.region, country: town.country, name: name))
    }

    // MARK: - Review

    func reviewCounts(excluding excluded: [UUID]) async throws -> PhotoReviewCounts {
        try await post(PhotoReviewCounts.self, "/review/lists", PhotoReviewRequest(excludedPhotoIds: excluded))
    }

    func photosToReview(_ list: PhotoReviewList, excluding excluded: [UUID], limit: Int) async throws -> PhotoPage {
        try await post(
            PhotoPage.self, "/review/photos",
            PhotoReviewListRequest(list: list.code, excludedPhotoIds: excluded, limit: limit))
    }

    func groupsToReview(
        _ list: PhotoReviewList, excluding excluded: [UUID], limit: Int
    ) async throws -> PhotoGroupsResponse {
        try await post(
            PhotoGroupsResponse.self, "/review/groups",
            PhotoReviewListRequest(list: list.code, excludedPhotoIds: excluded, limit: limit))
    }

    func setKept(_ isKept: Bool, photoIDs: [UUID]) async throws {
        try await update("/review/kept", photoIDs) { PhotosKeptRequest(photoIds: $0, kept: isKept) }
    }

    func markNew(_ photoIDs: [UUID]) async throws {
        try await setFlags(of: photoIDs, isOrganized: false)
    }

    func photos(_ photoIDs: [UUID]) async throws -> [EntityThumbnail] {
        var photos: [EntityThumbnail] = []
        for batch in photoIDs.batches(of: 200) { photos += try await client.fetchEntityThumbnails(ids: batch) }
        return photos
    }

    func setCompared(_ isCompared: Bool, photoIDs: [UUID]) async throws {
        try await update("/review/compared", photoIDs) { PhotosComparedRequest(photoIds: $0, compared: isCompared) }
    }

    func organizeNewPhotos(excluding excluded: [UUID]) async throws {
        _ = try await post(
            PhotosUpdatedResponse.self, "/review/organize-all", PhotoReviewRequest(excludedPhotoIds: excluded))
    }
}
