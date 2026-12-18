import SwiftUI

#if os(iOS) || os(macOS)
    /// One day of the compact month grid beside the day pane: its number, a highlight
    /// when it is selected, and a marker for each of its first three releases.
    struct ReleaseCalendarMonthDayCell: View {
        let date: Date
        let displayedMonth: Date?
        let events: [ReleaseCalendarEvent]
        let isSelected: Bool
        let action: () -> Void

        var body: some View {
            Button(action: action) {
                VStack(spacing: PrismediaSpacing.extraExtraSmall) {
                    Text(date, format: .dateTime.day())
                        .font(.callout.weight(isSelected || isToday ? .bold : .regular))
                        .monospacedDigit()
                        .foregroundStyle(numberStyle)
                        .minimumScaleFactor(0.65)
                        .frame(maxWidth: .infinity, minHeight: PrismediaSpacing.section)
                        .background {
                            if isSelected {
                                Circle().fill(PrismediaColor.accent)
                            } else if isToday {
                                Circle().strokeBorder(PrismediaColor.accent, lineWidth: PrismediaLayout.hairline)
                            }
                        }
                    HStack(spacing: PrismediaSpacing.extraExtraSmall) {
                        ForEach(events.prefix(ReleaseCalendarDatePolicy.visibleDayEventLimit)) { event in
                            Circle()
                                .fill(PrismediaColor.entityAccent(for: event.kind))
                                .frame(width: PrismediaSpacing.extraSmall, height: PrismediaSpacing.extraSmall)
                        }
                    }
                    .frame(height: PrismediaSpacing.extraSmall)
                }
                .frame(maxWidth: .infinity)
                .frame(minHeight: PrismediaLayout.minimumHitTarget)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .opacity(isInDisplayedMonth ? 1 : 0.45)
            .accessibilityLabel(accessibilityLabel)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
        }

        private var numberStyle: Color {
            if isSelected { return PrismediaColor.onAccent }
            if isToday { return PrismediaColor.accent }
            return PrismediaColor.textPrimary
        }

        private var isToday: Bool {
            Calendar.current.isDateInToday(date)
        }

        private var isInDisplayedMonth: Bool {
            displayedMonth.map { Calendar.current.isDate(date, equalTo: $0, toGranularity: .month) } ?? true
        }

        private var accessibilityLabel: String {
            let day = date.formatted(date: .complete, time: .omitted)
            switch events.count {
            case 0: return day
            case 1: return "\(day), 1 release"
            default: return "\(day), \(events.count) releases"
            }
        }
    }
#endif

#if DEBUG && (os(iOS) || os(macOS))
    #Preview("Selected Release Day") {
        HStack {
            ReleaseCalendarMonthDayCell(
                date: ReleaseCalendarPreviewFixtures.day,
                displayedMonth: ReleaseCalendarPreviewFixtures.day,
                events: ReleaseCalendarPreviewFixtures.events,
                isSelected: true,
                action: {}
            )
            ReleaseCalendarMonthDayCell(
                date: ReleaseCalendarPreviewFixtures.day,
                displayedMonth: ReleaseCalendarPreviewFixtures.day,
                events: ReleaseCalendarPreviewFixtures.events,
                isSelected: false,
                action: {}
            )
        }
        .frame(width: 120)
        .padding()
        .preferredColorScheme(.dark)
    }
#endif
