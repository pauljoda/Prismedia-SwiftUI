import Foundation

/// A time on the clock of the place where something happened, such as when a photo was taken. It names no
/// time zone, so it reads the same wherever it is shown.
public struct LocalDateTime: Codable, Hashable, Comparable, Sendable {
    /// The same clock time in GMT. Only for arithmetic and for controls set to ``timeZone``.
    public let date: Date

    /// The time zone in which ``date`` reads as this time.
    public static let timeZone = TimeZone(secondsFromGMT: 0)!

    public init(date: Date) {
        self.date = Date(timeIntervalSinceReferenceDate: date.timeIntervalSinceReferenceDate.rounded(.down))
    }

    /// Reads `yyyy-MM-ddTHH:mm:ss`, with or without fractions of a second.
    public init?(_ value: String) {
        guard let date = try? Date(String(value.prefix(19)), strategy: Self.format) else { return nil }
        self.init(date: date)
    }

    /// What the clock shows for the person now.
    public static func now(_ now: Date = .now, timeZone: TimeZone = .current) -> LocalDateTime {
        LocalDateTime(date: now.addingTimeInterval(Double(timeZone.secondsFromGMT(for: now))))
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let value = try container.decode(String.self)
        guard let time = LocalDateTime(value) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unrecognized local time: \(value)")
        }
        self = time
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(wireValue)
    }

    public var wireValue: String { date.formatted(Self.format) }

    public var day: LocalDay { LocalDay(wireValue)! }

    public func adding(minutes: Int) -> LocalDateTime {
        LocalDateTime(date: date.addingTimeInterval(Double(minutes) * 60))
    }

    /// Whole minutes from this time to another, leaving out their seconds.
    public func minutes(to other: LocalDateTime) -> Int {
        func minute(_ time: LocalDateTime) -> Double { (time.date.timeIntervalSinceReferenceDate / 60).rounded(.down) }
        return Int(minute(other) - minute(self))
    }

    public func formatted(
        date dateStyle: Date.FormatStyle.DateStyle = .abbreviated,
        time timeStyle: Date.FormatStyle.TimeStyle = .shortened
    ) -> String {
        var style = Date.FormatStyle(date: dateStyle, time: timeStyle)
        style.timeZone = Self.timeZone
        return date.formatted(style)
    }

    public static func < (left: LocalDateTime, right: LocalDateTime) -> Bool { left.date < right.date }

    private static let format = Date.ISO8601FormatStyle(timeZone: timeZone)
        .year().month().day().dateSeparator(.dash)
        .time(includingFractionalSeconds: false).timeSeparator(.colon)
}
