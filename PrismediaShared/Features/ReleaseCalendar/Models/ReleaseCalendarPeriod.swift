import Foundation

/// Inclusive civil-day ranges for the release API. Month requests include
/// neighboring days on the grid so selecting one never needs a second fetch.
enum ReleaseCalendarPeriod: String, CaseIterable, Sendable {
    case month = "Month"
    case week = "Week"
    case upcoming = "Upcoming"

    func days(containing date: Date, calendar: Calendar = .current) -> [Date] {
        if self == .month { return ReleaseCalendarDatePolicy.gridDays(containing: date, calendar: calendar) }
        let day = calendar.startOfDay(for: date)
        let start = self == .week ? calendar.dateInterval(of: .weekOfYear, for: day)?.start ?? day : day
        return (0..<(self == .week ? 7 : 30)).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }

    func shifted(_ date: Date, by offset: Int, calendar: Calendar = .current) -> Date {
        switch self {
        case .month:
            let start = calendar.dateInterval(of: .month, for: date)?.start ?? date
            return calendar.date(byAdding: .month, value: offset, to: start) ?? date
        case .week, .upcoming:
            return calendar.date(byAdding: .day, value: offset * (self == .week ? 7 : 30), to: date) ?? date
        }
    }

    func interval(containing date: Date, calendar: Calendar = .current) -> DateInterval {
        let days = days(containing: date, calendar: calendar)
        return DateInterval(start: days.first ?? date, end: days.last ?? date)
    }
}
