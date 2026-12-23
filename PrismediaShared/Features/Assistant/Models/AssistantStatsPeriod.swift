import Foundation

/// Time spent over one stretch of days, and what most of it went to.
struct AssistantStatsPeriod: Decodable, Hashable {
    let viewingSeconds: Double
    let listeningSeconds: Double
    let readingSeconds: Double
    let top: [AssistantStatsEntry]

    var hasTime: Bool { viewingSeconds + listeningSeconds + readingSeconds > 0 }
}
