import Foundation

/// The server returns one entry for every requested ID, including unavailable selections.
struct BulkEditPreviewResponse: Decodable, Sendable {
    let items: [BulkEditPreviewItem]
}
