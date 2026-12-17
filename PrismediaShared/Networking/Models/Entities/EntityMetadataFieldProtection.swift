import Foundation

/// Provider protection returned by the metadata-fields endpoint. Unknown field
/// codes are ignored so new server fields do not hide known locks.
public struct EntityMetadataFieldProtection: Decodable, Sendable {
    public let field: String
    public let isLocked: Bool
}
