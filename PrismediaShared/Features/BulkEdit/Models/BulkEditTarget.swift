import Foundation

/// Retry state never retains item titles or artwork.
struct BulkEditTarget: Equatable, Sendable {
    let entityID: UUID
    let revision: String
}
