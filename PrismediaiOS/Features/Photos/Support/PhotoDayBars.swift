import Foundation

/// How many photos were taken when, divided into bars of equally many days.
struct PhotoDayBars: Hashable, Sendable {
    struct Bar: Hashable, Sendable {
        let days: PhotoDayRange
        var count = 0
    }

    struct Label: Hashable, Sendable {
        let text: String
        /// Where its first day is, from 0 to 1.
        let start: Double
    }

    /// Every day the bars stand for: the whole years that hold the chosen days or all photos.
    let years: PhotoDayRange
    private(set) var bars: [Bar]

    /// - Parameters:
    ///   - days: Days with photos, oldest first.
    ///   - chosen: Days that are told apart best, or nil for all.
    ///   - most: How many bars there is room for.
    init?(_ days: [PhotoMapOverview.Day], chosen: PhotoDayRange?, most: Int) {
        guard most > 0, let first = chosen?.first ?? days.first?.date, let last = chosen?.last ?? days.last?.date
        else { return nil }
        years = PhotoDayRange(
            first: LocalDay(year: first.year, month: 1, day: 1), last: LocalDay(year: last.year, month: 12, day: 31))
        let start = Self.number(years.first)
        let length = Self.number(years.last) - start + 1
        let size = (length + most - 1) / most
        bars = stride(from: 0, to: length, by: size).map { offset in
            Bar(
                days: PhotoDayRange(
                    first: Self.day(start + offset), last: Self.day(start + min(offset + size, length) - 1)))
        }
        for day in days where years.contains(day.date) {
            bars[(Self.number(day.date) - start) / size].count += day.count
        }
    }

    /// Where some days are within the years, from 0 to 1.
    func portion(of days: PhotoDayRange) -> ClosedRange<Double> {
        let start = Double(Self.number(years.first))
        let length = Double(Self.number(years.last)) - start + 1
        func portion(_ number: Int) -> Double { min(1, max(0, (Double(number) - start) / length)) }
        return portion(Self.number(days.first))...portion(Self.number(days.last) + 1)
    }

    /// The days of all bars from one through another, each given by where it is from 0 to 1.
    func days(from start: Double, to end: Double) -> PhotoDayRange {
        func bar(_ portion: Double) -> Bar {
            bars[min(bars.count - 1, max(0, Int(portion * Double(bars.count))))]
        }
        return PhotoDayRange(first: bar(min(start, end)).days.first, last: bar(max(start, end)).days.last)
    }

    /// Months within a single year, and otherwise years.
    ///
    /// - Parameter most: How many labels there is room for.
    func labels(most: Int) -> [Label] {
        let isSingleYear = years.first.year == years.last.year
        let starts =
            isSingleYear
            ? (1...12).map { LocalDay(year: years.first.year, month: $0, day: 1) }
            : (years.first.year...years.last.year).map { LocalDay(year: $0, month: 1, day: 1) }
        let step = max(1, (starts.count + most - 1) / max(1, most))
        let style = Date.FormatStyle(timeZone: LocalDateTime.timeZone)
        return stride(from: 0, to: starts.count, by: step).map { index in
            let day = starts[index]
            return Label(
                text: day.date.formatted(isSingleYear ? style.month(.abbreviated) : style.year()),
                start: portion(of: PhotoDayRange(first: day, last: day)).lowerBound)
        }
    }

    private static let length = 86_400.0

    private static func number(_ day: LocalDay) -> Int { Int((day.date.timeIntervalSince1970 / length).rounded()) }

    private static func day(_ number: Int) -> LocalDay {
        LocalDateTime(date: Date(timeIntervalSince1970: Double(number) * length)).day
    }
}
