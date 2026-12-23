import Foundation

/// A title, series, artist or genre and the time spent on it.
struct AssistantStatsEntry: Decodable, Hashable, Identifiable {
    let id: UUID
    let kind: String
    let title: String
    let seconds: Double

    var entityKind: EntityKind { EntityKind(rawValue: kind) }
}
