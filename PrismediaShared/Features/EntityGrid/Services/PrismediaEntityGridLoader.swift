import Foundation

public struct PrismediaEntityGridLoader: EntityGridLoading, Sendable {
    private let client: PrismediaAPIClient

    public init(client: PrismediaAPIClient) {
        self.client = client
    }

    public var allowsNsfwContent: Bool { client.allowsNsfwContent }

    public func load(
        query: EntityListQuery,
        limit: Int,
        search: String?,
        cursor: String?
    ) async throws -> EntityListResponse {
        var pageQuery = query
        pageQuery.cursor = cursor
        #if os(tvOS)
            // Apply the playback constraint after restoring grid preferences.
            if pageQuery.referencedBy != nil {
                pageQuery.wanted = false
                pageQuery.hasFile = true
                pageQuery.acquisitionStatus = nil
            }
        #endif
        return try await client.listEntities(
            pageQuery,
            limit: limit,
            search: search
        )
    }

    public func referenceCounts(for id: UUID) async throws -> [EntityKindCount] {
        let thumbnails = try await client.fetchEntityThumbnails(ids: [id])
        return thumbnails.first { $0.id == id }?.referenceCounts ?? []
    }

    public func imageLibraries() async throws -> [RequestLibraryRoot] {
        try await client.listRequestLibraryRoots().filter { $0.scanImages && (allowsNsfwContent || !$0.isNsfw) }
    }
}
