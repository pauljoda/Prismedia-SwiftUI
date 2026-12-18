import Foundation

/// The tab and sidebar shells share this selection across a fold. Keep
/// fetched titles and artwork in the screen, scoped to its visibility policy.
struct ReleaseCalendarSelection: Equatable {
    var period = ReleaseCalendarPeriod.month
    var anchor: Date = .now
    var selectedDay: Date?
    var media: EntityKind?
    var milestone: EntityDateType?
    var search = ""

    var isFiltered: Bool { media != nil || milestone != nil || !search.isEmpty }

    mutating func clearFilters() {
        media = nil
        milestone = nil
        search = ""
    }

    mutating func switchPeriod(to period: ReleaseCalendarPeriod) {
        guard self.period != period else { return }
        self.period = period
        if period == .upcoming {
            anchor = .now
            selectedDay = nil
        } else {
            anchor = selectedDay ?? anchor
        }
    }
}
