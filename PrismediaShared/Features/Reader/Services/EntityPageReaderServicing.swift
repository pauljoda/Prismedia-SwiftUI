import Foundation

/// Generic reader transport for manifest metadata and ordinal page resources.
public protocol EntityPageReaderServicing: EntityDetailLoading, Sendable {
    /// Complete direct children, including those beyond the detail page's first batch.
    func loadReaderChildren(parentIDs: [UUID]) async throws -> [EntityChildrenBatchGroup]
    func loadEntityReaderManifest(id: UUID) async throws -> EntityReaderManifest
    func loadEntityReaderPageData(id: UUID, ordinal: Int) async throws -> Data
}

extension EntityPageReaderServicing {
    public func loadReaderChildren(parentIDs: [UUID]) async throws -> [EntityChildrenBatchGroup] {
        var groups = [EntityChildrenBatchGroup]()
        for id in parentIDs {
            let detail = try await loadEntity(id: id)
            groups.append(.init(parentId: id, items: detail.childrenByKind.flatMap(\.entities)))
        }
        return groups
    }

    public func loadEntityReaderManifest(id: UUID) async throws -> EntityReaderManifest {
        throw BookReaderManifestError.noReadablePages
    }

    public func loadEntityReaderPageData(id: UUID, ordinal: Int) async throws -> Data {
        throw BookReaderManifestError.noReadablePages
    }
}
