import Foundation

/// Membership row IDs in the intended playback order.
struct CollectionReorderItemsRequest: Encodable, Sendable {
    let itemIds: [UUID]
}
