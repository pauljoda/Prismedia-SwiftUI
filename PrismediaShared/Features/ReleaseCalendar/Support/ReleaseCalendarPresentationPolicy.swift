import Foundation

public enum ReleaseCalendarPresentationPolicy {
    public static func title(for event: ReleaseCalendarEvent) -> String {
        [event.grandparentTitle, event.parentTitle, event.title]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: " · ")
    }

    public static func entityLink(for event: ReleaseCalendarEvent) -> EntityLink {
        EntityLink(
            entityID: event.entityID,
            kind: event.kind,
            parentEntityID: event.parentEntityID,
            parentKind: event.parentKind
        )
    }

    public static func groupedByDay(
        _ events: [ReleaseCalendarEvent],
        calendar: Calendar = .current
    ) -> [Date: [ReleaseCalendarEvent]] {
        Dictionary(grouping: events.filter { $0.precision == .day }) { event in
            ReleaseCalendarDatePolicy.date(from: event.date, calendar: calendar) ?? .distantPast
        }
        .mapValues { events in
            events.sorted {
                ($0.dateType.milestoneOrder, title(for: $0))
                    < ($1.dateType.milestoneOrder, title(for: $1))
            }
        }
    }
}
