import Foundation

/// A new selection opens a draft. Reopening the last receipt requires no cached titles.
struct BulkEditPresentation: Identifiable {
    let id = UUID()
    let items: [EntityThumbnail]
}
