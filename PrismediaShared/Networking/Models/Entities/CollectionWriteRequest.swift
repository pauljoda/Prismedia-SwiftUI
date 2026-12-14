import Foundation

/// Body for `POST` and `PUT /api/collections`. Without cover fields, the server makes a mosaic cover.
struct CollectionWriteRequest: Encodable, Sendable {
    let title: String
    let description: String?
    let mode: CollectionMode
    /// The rules of a dynamic collection as JSON; nil for a manual one.
    var ruleTreeJson: String?
    var coverMode: String?
    var coverItemId: UUID?
    let isNsfw: Bool
    let isShared: Bool
}
