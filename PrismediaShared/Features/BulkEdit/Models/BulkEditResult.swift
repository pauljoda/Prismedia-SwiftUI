import Foundation

/// Acknowledgement of a single item, including idempotent replays.
struct BulkEditResult: Decodable, Sendable {
    let changed: Bool
    let skipped: Bool
}
