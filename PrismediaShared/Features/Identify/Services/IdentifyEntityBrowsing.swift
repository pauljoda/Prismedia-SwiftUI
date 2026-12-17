import Foundation

public protocol IdentifyEntityBrowsing: Sendable {
    func entities(kind: EntityKind, organized: Bool?, search: String?) async throws -> [EntityThumbnail]
    func detail(entityID: UUID, kind: EntityKind) async throws -> EntityDetail
    func fieldProtection(entityID: UUID) async throws -> [EntityMetadataFieldProtection]
}

extension IdentifyEntityBrowsing {
    public func fieldProtection(entityID: UUID) async throws -> [EntityMetadataFieldProtection] { [] }
}
