import Foundation

/// The photo calls of a Prismedia server.
struct PhotosService: PhotoTimelineLoading, PhotoAlbumLoading {
    let client: PrismediaAPIClient

    static let path = "/api/photos"

    var visibility: URLQueryItem {
        URLQueryItem(name: "hideNsfw", value: client.allowsNsfwContent ? "false" : "true")
    }

    func get<T: Decodable>(_ type: T.Type, _ endpoint: String, _ items: [URLQueryItem] = []) async throws -> T {
        try await client.send(type, path: Self.path + endpoint, queryItems: items + [visibility])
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

    func albums() async throws -> [PhotoAlbum] {
        try await get(PhotoAlbumsResponse.self, "/albums").albums
    }

    func album(_ id: UUID) async throws -> PhotoAlbum {
        try await get(PhotoAlbum.self, "/albums/\(id.uuidString.lowercased())")
    }
}
