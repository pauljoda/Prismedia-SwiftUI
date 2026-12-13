import Foundation

/// A calendar day without a time zone, written `yyyy-MM-dd`.
public struct LocalDay: Codable, Hashable, Comparable, Sendable {
    public let year: Int
    public let month: Int
    public let day: Int

    public init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    /// Reads the day from the start of a date or a date with a time.
    public init?(_ value: String) {
        let parts = value.prefix(10).split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3, 1...12 ~= parts[1], 1...31 ~= parts[2] else { return nil }
        self.init(year: parts[0], month: parts[1], day: parts[2])
    }

    /// The day it is for the person, in their own time zone.
    public static func today(_ now: Date = .now, calendar: Calendar = .current) -> LocalDay {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        let parts = gregorian.dateComponents([.year, .month, .day], from: now)
        return LocalDay(year: parts.year!, month: parts.month!, day: parts.day!)
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let value = try container.decode(String.self)
        guard let day = LocalDay(value) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unrecognized day: \(value)")
        }
        self = day
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(wireValue)
    }

    public var wireValue: String { String(format: "%04d-%02d-%02d", year, month, day) }

    public var localMonth: LocalMonth { LocalMonth(year: year, month: month) }

    /// The start of the day in GMT, for controls and formats set to ``LocalDateTime/timeZone``.
    public var date: Date {
        Self.calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }

    public static func < (left: LocalDay, right: LocalDay) -> Bool {
        (left.year, left.month, left.day) < (right.year, right.month, right.day)
    }

    static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = LocalDateTime.timeZone
        return calendar
    }()
}
