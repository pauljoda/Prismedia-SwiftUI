import Foundation

public struct EntityGridTopContentContext: Equatable, Sendable {
    public let query: EntityListQuery
    public let search: String?
    public let visibleItemCount: Int
    /// Locally filtered collections must retain the grid's order during playback.
    let collectionIDs: [UUID]

    public init(
        query: EntityListQuery,
        search: String?,
        visibleItemCount: Int,
        collectionIDs: [UUID] = []
    ) {
        self.query = query
        self.search = search
        self.visibleItemCount = visibleItemCount
        self.collectionIDs = collectionIDs
    }
}
