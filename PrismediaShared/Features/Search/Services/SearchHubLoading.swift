import Foundation

public protocol SearchHubLoading: Sendable {
    var allowsNsfwContent: Bool { get }

    /// The enabled libraries accessible to the signed-in account.
    func libraryRoots() async throws -> [RequestLibraryRoot]
    func loadRecent(limit: Int) async throws -> EntityListResponse
    func search(
        query: String,
        filters: SearchHubFilterState,
        limit: Int,
        cursor: String?
    ) async throws -> EntityListResponse
}

extension SearchHubLoading {
    public func libraryRoots() async throws -> [RequestLibraryRoot] { [] }

    func search(query: String, limit: Int, cursor: String?) async throws -> EntityListResponse {
        try await search(
            query: query,
            filters: SearchHubFilterState(),
            limit: limit,
            cursor: cursor
        )
    }
}
