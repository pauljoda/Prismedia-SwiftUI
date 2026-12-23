import Foundation

/// What the person watched, listened to and read between two days, with the days before for comparison.
struct AssistantStats: Decodable, Hashable {
    /// First and last day, as `yyyy-MM-dd` in the person's own calendar.
    let from: String
    let to: String
    let current: AssistantStatsPeriod
    let before: AssistantStatsPeriod?
}
