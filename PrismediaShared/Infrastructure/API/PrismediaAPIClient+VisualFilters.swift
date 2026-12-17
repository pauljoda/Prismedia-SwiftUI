import Foundation

extension PrismediaAPIClient: VisualFilterServicing {
    private func picturePath(_ id: UUID) -> String {
        "/api/entities/\(id.uuidString.lowercased())/visual-filters"
    }

    private var pictureVisibility: [URLQueryItem] {
        [URLQueryItem(name: "hideNsfw", value: String(!allowsNsfwContent))]
    }

    func state(for entityID: UUID) async throws -> VisualFilterState {
        try await send(VisualFilterState.self, path: picturePath(entityID), queryItems: pictureVisibility)
    }

    func save(_ adjustments: VisualAdjustments, for entityID: UUID) async throws -> VisualFilterState {
        try await send(
            VisualFilterState.self, path: picturePath(entityID), method: "PUT",
            queryItems: pictureVisibility, body: adjustments
        )
    }

    func remove(for entityID: UUID) async throws -> VisualFilterState {
        try await send(
            VisualFilterState.self, path: picturePath(entityID), method: "DELETE", queryItems: pictureVisibility
        )
    }

    func sources(for entityID: UUID, search: String, offset: Int) async throws -> VisualFilterSourcePage {
        var items = pictureVisibility
        items.append(URLQueryItem(name: "offset", value: String(offset)))
        if !search.isEmpty { items.append(URLQueryItem(name: "search", value: search)) }
        return try await send(VisualFilterSourcePage.self, path: picturePath(entityID) + "/sources", queryItems: items)
    }
}
