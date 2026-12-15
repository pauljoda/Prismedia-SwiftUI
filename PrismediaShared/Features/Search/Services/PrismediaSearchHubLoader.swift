import Foundation

public struct PrismediaSearchHubLoader: SearchHubLoading, Sendable {
    private let client: PrismediaAPIClient

    private let previewGroups: [[EntityKind]]

    /// Compact Browse reuses one bounded recent query per library group for tab hints.
    /// Wider shells retain the representative artwork queries used by their mode cards.
    public init(client: PrismediaAPIClient, browseModes: [AppMode]? = nil) {
        self.client = client
        previewGroups = browseModes?.map { $0.libraryKinds.filter(SearchHubKindCatalog.allKinds.contains) }
            .filter { !$0.isEmpty } ?? SearchHubCatalog.previewKinds.map { [$0] }
    }

    public var allowsNsfwContent: Bool { client.allowsNsfwContent }

    /// Only libraries granted to the current account are available for narrowing a search.
    public func libraryRoots() async throws -> [RequestLibraryRoot] {
        try await client.listRequestLibraryRoots()
    }

    public func loadRecent(limit: Int) async throws -> EntityListResponse {
        guard !previewGroups.isEmpty else { return EntityListResponse(items: []) }
        let itemLimit = max(1, limit / previewGroups.count)
        let indexedItems = try await withThrowingTaskGroup(
            of: (Int, [EntityThumbnail]).self,
            returning: [(Int, [EntityThumbnail])].self
        ) { group in
            for (index, kinds) in previewGroups.enumerated() {
                group.addTask { [client] in
                    let response = try await client.listEntities(
                        EntityListQuery(kinds: kinds, sort: PrismediaContractCodes.EntityListSort.dateAdded, sortDescending: true),
                        limit: itemLimit
                    )
                    return (index, response.items)
                }
            }

            var results: [(Int, [EntityThumbnail])] = []
            for try await result in group {
                results.append(result)
            }
            return results
        }
        let items =
            indexedItems
            .sorted { $0.0 < $1.0 }
            .flatMap(\.1)
        return EntityListResponse(items: items, totalCount: items.count)
    }

    /// Use the same server scope for title matches, filter-only discovery and subsequent pages.
    public func search(
        query: String,
        filters: SearchHubFilterState,
        limit: Int,
        cursor: String?
    ) async throws -> EntityListResponse {
        let kinds = filters.matchingKinds
        // An empty API kind list means every kind, not an empty intersection.
        guard !kinds.isEmpty else { return EntityListResponse(items: []) }
        var request = EntityListQuery(
            kinds: kinds,
            sort: PrismediaContractCodes.EntityListSort.relevance,
            favorite: filters.favorite ? true : nil,
            organized: filters.organized,
            ratingMin: filters.minimumRating,
            status: filters.status,
            hasFile: filters.hasFile,
            libraryRootID: filters.libraryRoot?.id,
            durationMaxSeconds: filters.durationMaxSeconds,
            relationIDs: filters.relations.map(\.id),
            cursor: cursor
        )
        if !isLegacyServer {
            do {
                return try await client.listEntities(request, limit: limit, search: query)
            } catch PrismediaAPIError.httpStatus(400, let problem)
                where problem?.code == PrismediaContractCodes.ProblemCode.requestInvalid {
                // A pre-discovery server rejects the relevance sort. Confirm its version only
                // on rejection and remember the result for the rest of this session.
                _ = try await client.loadServerVersion()
                guard isLegacyServer else { throw PrismediaAPIError.httpStatus(400, problem) }
            }
        }

        guard request.durationMaxSeconds == nil, request.relationIDs.isEmpty else {
            throw SearchHubCompatibilityError.requiresDiscovery
        }
        request.sort = nil
        if kinds == SearchHubKindCatalog.kinds { request.kinds = [] }
        return try await client.listEntities(request, limit: limit, search: query)
    }

    private var isLegacyServer: Bool {
        guard let resolution = client.serverVersionCache.resolution else { return false }
        guard let version = resolution else { return true }
        return version < .searchDiscovery
    }
}
