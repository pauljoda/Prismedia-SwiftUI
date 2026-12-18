import Foundation

/// One projection shared by the day grid, date index and release cards.
/// Month- and year-only dates belong to their own sections, never a day.
struct ReleaseCalendarSchedule {
    let dates: [Date]
    let days: [Date]
    let focusedDay: Date
    let byDay: [Date: [ReleaseCalendarEvent]]
    let undated: [String: [ReleaseCalendarEvent]]

    init(_ events: [ReleaseCalendarEvent], selection: ReleaseCalendarSelection, today: Date = .now, calendar: Calendar = .current) {
        let dates = selection.period.days(containing: selection.anchor, calendar: calendar)
        self.dates = dates
        let term = selection.search.trimmingCharacters(in: .whitespacesAndNewlines)
        let matches = events.filter { event in
            (selection.media == nil || event.kind == selection.media)
                && (selection.milestone == nil || event.dateType == selection.milestone)
                && (term.isEmpty || ReleaseCalendarPresentationPolicy.title(for: event).localizedStandardContains(term))
        }
        let grouped = ReleaseCalendarPresentationPolicy.groupedByDay(matches, calendar: calendar)
        byDay = grouped
        let days = dates.filter { date in
            grouped[date] != nil && (selection.period != .month
                || calendar.isDate(date, equalTo: selection.anchor, toGranularity: .month))
        }
        self.days = days
        if selection.period == .month {
            focusedDay = ReleaseCalendarDatePolicy.focusedDay(
                selected: selection.selectedDay, in: selection.anchor, today: today, releaseDays: days, calendar: calendar)
        } else if let selected = selection.selectedDay, dates.contains(selected) {
            focusedDay = selected
        } else {
            focusedDay = days.first { $0 >= calendar.startOfDay(for: today) } ?? days.first ?? dates.first ?? selection.anchor
        }

        let interval = selection.period == .month
            ? ReleaseCalendarDatePolicy.monthInterval(containing: selection.anchor, calendar: calendar)
            : selection.period.interval(containing: selection.anchor, calendar: calendar)
        let uncertain = matches.filter { event in
            guard event.precision != .day, let interval,
                let day = ReleaseCalendarDatePolicy.date(from: event.date, calendar: calendar),
                let estimate = calendar.dateInterval(of: event.precision == .year ? .year : .month, for: day)
            else { return false }
            return estimate.start <= interval.end && estimate.end > interval.start
        }
        undated = Dictionary(grouping: uncertain, by: \.value)
    }
}
