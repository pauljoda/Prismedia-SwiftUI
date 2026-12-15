import Foundation

/// The saved wire scope. An empty kind list means all searchable types, never zero matches.
struct SearchPinCriteria: Codable, Hashable, Sendable {
    let query: String
    let kinds: [EntityKind]
    let ratingMin: Int?
    let favorite: Bool?
    let organized: Bool?
    let hasFile: Bool?
    let status: String?
    let libraryRootID: UUID?
    let durationMaxSeconds: Int?
    let relationIDs: [UUID]?

    private enum CodingKeys: String, CodingKey {
        case query, kinds, ratingMin, favorite, organized, hasFile, status, durationMaxSeconds
        case libraryRootID = "libraryRootId"
        case relationIDs = "relationIds"
    }

    init(query: String, filters: SearchHubFilterState) throws {
        guard filters.dateFrom == nil, filters.dateTo == nil else { throw SearchPinError.dateRange }
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.utf16.count != 1, !trimmed.contains("\0"), !trimmed.isEmpty || !filters.isDefault
        else { throw SearchPinError.invalidQuery }
        guard !filters.selectedKinds.isEmpty, filters.selectedKinds.isSubset(of: SearchHubKindCatalog.allKinds),
            filters.relations.allSatisfy({ $0.kind == .person || $0.kind == .tag })
        else { throw SearchPinError.unsupportedFilter }

        self.query = trimmed
        kinds = Self.orderedKinds(filters.selectedKinds)
        ratingMin = filters.minimumRating
        favorite = filters.favorite ? true : nil
        organized = filters.organized
        hasFile = filters.hasFile
        status = filters.status
        libraryRootID = filters.libraryRoot?.id
        durationMaxSeconds = filters.durationMaxSeconds
        relationIDs = Self.orderedRelations(filters.relations.map(\.id))
        try validate()
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        query = try values.decode(String.self, forKey: .query)
        kinds = Self.orderedKinds(try values.decode(Set<EntityKind>.self, forKey: .kinds))
        favorite = try values.decodeIfPresent(Bool.self, forKey: .favorite)
        organized = try values.decodeIfPresent(Bool.self, forKey: .organized)
        hasFile = try values.decodeIfPresent(Bool.self, forKey: .hasFile)
        status = try values.decodeIfPresent(String.self, forKey: .status)
        libraryRootID = try values.decodeIfPresent(UUID.self, forKey: .libraryRootID)
        relationIDs = Self.orderedRelations(try values.decodeIfPresent([UUID].self, forKey: .relationIDs) ?? [])
        func integer(_ key: CodingKeys) throws -> Int? {
            guard values.contains(key), try !values.decodeNil(forKey: key) else { return nil }
            return try values.decodeFlexibleInt(forKey: key)
        }
        ratingMin = try integer(.ratingMin)
        durationMaxSeconds = try integer(.durationMaxSeconds)
    }

    private static func orderedKinds(_ selection: Set<EntityKind>) -> [EntityKind] {
        if selection == SearchHubKindCatalog.allKinds { return [] }
        // Keep unfamiliar types so validation refuses to widen a newer client's pin.
        let unknown = selection.subtracting(SearchHubKindCatalog.allKinds)
        return SearchHubKindCatalog.kinds.filter(selection.contains) + unknown.sorted { $0.rawValue < $1.rawValue }
    }

    private static func orderedRelations(_ ids: [UUID]) -> [UUID]? {
        ids.isEmpty ? nil : Set(ids).sorted { $0.uuidString < $1.uuidString }
    }

    /// Validate at use time so an incompatible pin does not block other shelves or its own removal.
    func validate() throws {
        typealias Status = PrismediaContractCodes.EntityListStatus
        guard Set(kinds).isSubset(of: SearchHubKindCatalog.allKinds),
            status.map({ [Status.watched, Status.unwatched, Status.inProgress].contains($0) }) ?? true,
            favorite != false,
            ratingMin.map({ (1...5).contains($0) }) ?? true,
            durationMaxSeconds.map({ $0 > 0 }) ?? true
        else { throw SearchPinError.unsupportedFilter }
    }

    /// Rehydrate the non-relational filters before applying device-specific kind limits.
    var filters: SearchHubFilterState {
        SearchHubFilterState(
            selectedKinds: Set(kinds), minimumRating: ratingMin, status: status,
            favorite: favorite == true, hasFile: hasFile, organized: organized,
            durationMaxSeconds: durationMaxSeconds
        )
    }
}
