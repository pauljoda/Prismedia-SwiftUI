import Foundation

extension PrismediaAPIClient {
    private static var searchPinsPath: String { "/api/search-pins" }

    func searchPins() async throws -> [SearchPin] {
        try await send([SearchPin].self, path: Self.searchPinsPath)
    }

    func createSearchPin(_ request: SearchPinRequest) async throws -> SearchPin {
        try await send(SearchPin.self, path: Self.searchPinsPath, method: "POST", body: request)
    }

    func renameSearchPin(id: UUID, request: SearchPinRequest) async throws -> SearchPin {
        try await send(
            SearchPin.self, path: Self.searchPinsPath + "/" + id.uuidString.lowercased(),
            method: "PATCH", body: request
        )
    }

    func deleteSearchPin(id: UUID) async throws {
        try await sendExpectingNoContent(
            path: Self.searchPinsPath + "/" + id.uuidString.lowercased(), method: "DELETE"
        )
    }
}
