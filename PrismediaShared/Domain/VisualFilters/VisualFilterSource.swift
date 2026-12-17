import Foundation

/// A sample for testing a parent adjustment, never the editor's save target.
struct VisualFilterSource: Decodable, Identifiable, Sendable {
    let entityId: UUID
    let title: String
    let seasonTitle: String?
    let hasOverride: Bool

    var id: UUID { entityId }
    var label: String { [seasonTitle, title].compactMap { $0 }.joined(separator: " · ") }
}
