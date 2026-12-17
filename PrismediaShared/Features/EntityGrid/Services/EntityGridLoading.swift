import Foundation

public protocol EntityGridLoading: Sendable {
    var allowsNsfwContent: Bool { get }

    func load(
        query: EntityListQuery,
        limit: Int,
        search: String?,
        cursor: String?
    ) async throws -> EntityListResponse

    /// Distinct incoming links per kind, scoped to the current viewer.
    func referenceCounts(for id: UUID) async throws -> [EntityKindCount]

    /// The libraries whose images this account may see.
    func imageLibraries() async throws -> [RequestLibraryRoot]
}

public extension EntityGridLoading {
    func referenceCounts(for id: UUID) async throws -> [EntityKindCount] { [] }
}
