import Foundation

/// A calendar month without a time zone.
public struct LocalMonth: Hashable, Comparable, Sendable {
    public let year: Int
    public let month: Int

    public init(year: Int, month: Int) {
        self.year = year
        self.month = month
    }

    /// Number of days in the month.
    public var length: Int {
        LocalDay.calendar.range(of: .day, in: .month, for: firstDay.date)!.count
    }

    public var firstDay: LocalDay { LocalDay(year: year, month: month, day: 1) }

    /// Empty places before the first day in a calendar whose weeks start on a weekday, from 1 for Sunday.
    public func leadingDays(firstWeekday: Int) -> Int {
        (LocalDay.calendar.component(.weekday, from: firstDay.date) - firstWeekday + 7) % 7
    }

    public static func < (left: LocalMonth, right: LocalMonth) -> Bool {
        (left.year, left.month) < (right.year, right.month)
    }
}
