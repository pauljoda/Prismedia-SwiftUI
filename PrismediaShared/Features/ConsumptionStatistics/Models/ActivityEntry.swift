import Foundation

struct ActivityEntry: Identifiable, Sendable {
    let item: EntityThumbnail
    let event: ConsumptionStatisticsEvent?

    /// The scoped event still has a title and artwork when optional thumbnail enrichment is unavailable.
    var detailOnly = false

    var id: UUID { event?.id ?? item.id }
}
