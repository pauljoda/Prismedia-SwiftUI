import Foundation

/// Dates of photos in words.
enum PhotoDateText {
    static let noDate = String(localized: "No Date")

    /// Heading for a day of photos. The year is left out for the current one.
    static func day(_ day: LocalDay?, isShort: Bool = false, today: LocalDay = .today()) -> String {
        guard let day else { return noDate }
        var style = Date.FormatStyle(timeZone: LocalDateTime.timeZone)
            .weekday(isShort ? .abbreviated : .wide).day().month(isShort ? .abbreviated : .wide)
        if day.year != today.year { style = style.year() }
        return day.date.formatted(style)
    }

    /// A day with its year, such as "Sep 24, 2026".
    static func date(_ day: LocalDay) -> String {
        day.date.formatted(Date.FormatStyle(timeZone: LocalDateTime.timeZone).day().month(.abbreviated).year())
    }

    static func month(_ month: LocalMonth?, isShort: Bool = false) -> String {
        guard let month else { return noDate }
        return month.firstDay.date.formatted(
            Date.FormatStyle(timeZone: LocalDateTime.timeZone).month(isShort ? .abbreviated : .wide).year())
    }

    /// Days as a range, such as "Sep 24 – Oct 2, 2026".
    static func days(_ range: PhotoDayRange) -> String {
        let style = Date.IntervalFormatStyle(timeZone: LocalDateTime.timeZone).day().month(.abbreviated).year()
        // An interval ends where its last day begins, so both days are named.
        return (range.first.date..<max(range.first.date, range.last.date)).formatted(style)
    }

    /// The days in earlier years that share today's month and day, newest first.
    static func anniversaries(in days: [PhotoDay], today: LocalDay = .today()) -> [LocalDay] {
        days.compactMap(\.date).filter { $0 < today && $0.month == today.month && $0.day == today.day }
    }

    /// How far dates move, such as "+2 d 13 h".
    static func shift(_ minutes: Int) -> String {
        let total = abs(minutes)
        let parts = [(total / 1440, "d"), (total % 1440 / 60, "h"), (total % 60, "min")]
            .filter { $0.0 != 0 }.map { "\($0.0.formatted()) \($0.1)" }
        return parts.isEmpty ? "0 h" : (minutes < 0 ? "−" : "+") + parts.joined(separator: " ")
    }

    /// Length of a video, such as "1:05".
    static func duration(_ seconds: Double?) -> String? {
        guard let seconds, seconds > 0 else { return nil }
        let duration = Duration.seconds(max(1, seconds.rounded()))
        return duration.formatted(.time(pattern: seconds >= 3600 ? .hourMinuteSecond : .minuteSecond))
    }
}
