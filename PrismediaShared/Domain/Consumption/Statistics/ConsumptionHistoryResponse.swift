import Foundation

/// One page of events for the signed-in viewer, newest first.
struct ConsumptionHistoryResponse: Decodable, Sendable {
    let items: [ConsumptionStatisticsEvent]
    let hasMore: Bool
}
