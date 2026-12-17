import Foundation

/// A reachable but incomplete root permits a protected retry. Older servers
/// omitted partial, so a missing flag must never imply a safe retry.
struct AttentionStorageIssue: Identifiable, Equatable, Sendable {
    let libraryRootId: UUID
    let label: String
    let affectedFiles: Int
    let empty: Bool
    let partial: Bool

    var id: UUID { libraryRootId }
    var canRetry: Bool { partial && !empty }
}

extension AttentionStorageIssue: Decodable {
    private enum CodingKeys: String, CodingKey {
        case libraryRootId, label, affectedFiles, empty, partial
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        libraryRootId = try values.decode(UUID.self, forKey: .libraryRootId)
        label = try values.decode(String.self, forKey: .label)
        affectedFiles = try values.decodeFlexibleInt(forKey: .affectedFiles)
        empty = try values.decode(Bool.self, forKey: .empty)
        partial = try values.decodeIfPresent(Bool.self, forKey: .partial) ?? false
    }
}
