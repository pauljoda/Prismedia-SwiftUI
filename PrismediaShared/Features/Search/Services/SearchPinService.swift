import Foundation

/// Pins belong to the authenticated account. Reapply visibility and progress on every read.
struct SearchPinService: Sendable {
    let client: PrismediaAPIClient

    /// Older servers without the pins endpoint leave Home unchanged.
    func list() async throws -> [SearchPin] {
        do {
            return try await client.searchPins()
        } catch PrismediaAPIError.httpStatus(404, _) {
            return []
        }
    }

    func create(name: String, query: String, filters: SearchHubFilterState) async throws -> SearchPin {
        let criteria = try SearchPinCriteria(query: query, filters: filters)
        return try await client.createSearchPin(SearchPinRequest(name: name, criteria: criteria))
    }

    func rename(id: UUID, name: String) async throws -> SearchPin {
        try await client.renameSearchPin(id: id, request: SearchPinRequest(name: name))
    }

    func remove(id: UUID) async throws {
        try await client.deleteSearchPin(id: id)
    }

    /// Look up current labels under the current account. Never drop a missing selection and
    /// accidentally show a wider search, or reuse a private label from another session.
    func resolve(_ pin: SearchPin) async throws -> (query: String, filters: SearchHubFilterState) {
        let criteria = pin.criteria
        try criteria.validate()
        var filters = criteria.filters
        if let id = criteria.libraryRootID {
            let roots = try await client.listRequestLibraryRoots()
            guard let root = roots.first(where: { $0.id == id && (client.allowsNsfwContent || !$0.isNsfw) })
            else { throw SearchPinError.unavailableSelection }
            filters.libraryRoot = root
        }
        if let ids = criteria.relationIDs, !ids.isEmpty {
            let items = try await client.fetchEntityThumbnails(ids: ids)
            let available = Dictionary(grouping: items, by: \.id)
            filters.relations = try ids.map { id in
                guard let item = available[id]?.first, item.kind == .person || item.kind == .tag,
                    client.allowsNsfwContent || !item.isNsfw
                else { throw SearchPinError.unavailableSelection }
                return item
            }
        }
        return (criteria.query, filters)
    }

    /// One compact query per shelf. Keep IDs on the server side until someone opens the search.
    func preview(
        _ pin: SearchPin, allowedKinds: Set<EntityKind>? = nil, requiringSource: Bool = false
    ) async throws -> [EntityThumbnail] {
        let criteria = pin.criteria
        try criteria.validate()
        if requiringSource && criteria.hasFile == false { return [] }
        let kinds = criteria.filters.matchingKinds.filter { allowedKinds?.contains($0) ?? true }
        guard !kinds.isEmpty else { return [] }
        let request = EntityListQuery(
            kinds: kinds,
            sort: PrismediaContractCodes.EntityListSort.relevance,
            favorite: criteria.favorite,
            organized: criteria.organized,
            ratingMin: criteria.ratingMin,
            status: criteria.status,
            hasFile: requiringSource ? true : criteria.hasFile,
            libraryRootID: criteria.libraryRootID,
            durationMaxSeconds: criteria.durationMaxSeconds,
            relationIDs: criteria.relationIDs ?? []
        )
        let limit = 12
        let page = try await client.listEntityShelf(request, limit: limit, search: criteria.query)
        return Array(page.items.lazy.filter { item in
            kinds.contains(item.kind) && (client.allowsNsfwContent || !item.isNsfw)
                && (!requiringSource || item.hasSourceMedia)
        }.prefix(limit))
    }
}
