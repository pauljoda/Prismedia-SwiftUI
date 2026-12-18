import SwiftUI

#if os(iOS) || os(macOS)
    struct ReleaseCalendarNavigator: View {
        let selection: ReleaseCalendarSelection
        let schedule: ReleaseCalendarSchedule
        let showsIndex: Bool
        let onSelect: (Date) -> Void

        var body: some View {
            VStack(alignment: .leading, spacing: PrismediaSpacing.large) {
                if selection.period != .upcoming {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 0) {
                        ForEach(Array(weekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                            Text(symbol)
                                .font(.caption.bold())
                                .foregroundStyle(PrismediaColor.textSecondary)
                                .padding(.bottom, PrismediaSpacing.extraSmall)
                        }
                        ForEach(schedule.dates, id: \.self) { date in
                            ReleaseCalendarMonthDayCell(
                                date: date,
                                displayedMonth: selection.period == .month ? selection.anchor : nil,
                                events: schedule.byDay[date] ?? [],
                                isSelected: date == schedule.focusedDay,
                                action: { onSelect(date) }
                            )
                        }
                    }
                    .padding(.vertical, PrismediaSpacing.medium)
                    .padding(.horizontal, PrismediaSpacing.extraSmall)
                    .prismediaPanel()
                }
                if showsIndex && !schedule.days.isEmpty {
                    Text("Release Days")
                        .font(.headline)
                        .accessibilityAddTraits(.isHeader)
                    ForEach(schedule.days, id: \.self) { date in
                        Button { onSelect(date) } label: {
                            HStack(spacing: PrismediaSpacing.small) {
                                Text(date, format: .dateTime.weekday(.wide).month(.abbreviated).day())
                                Spacer()
                                Text((schedule.byDay[date] ?? []).count, format: .number)
                                    .monospacedDigit()
                                    .foregroundStyle(PrismediaColor.textSecondary)
                                Image(systemName: "chevron.forward")
                                    .font(.caption)
                                    .accessibilityHidden(true)
                            }
                            .frame(maxWidth: .infinity, minHeight: PrismediaLayout.minimumHitTarget)
                            .padding(.horizontal, PrismediaSpacing.medium)
                            .background(date == schedule.focusedDay ? PrismediaColor.controlFill : Color.clear,
                                        in: .rect(cornerRadius: PrismediaRadius.control))
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(date == schedule.focusedDay ? .isSelected : [])
                    }
                }
            }
        }

        private var weekdaySymbols: [String] {
            let calendar = Calendar.current
            let symbols = calendar.veryShortStandaloneWeekdaySymbols
            let offset = max(0, calendar.firstWeekday - 1)
            return Array(symbols[offset...] + symbols[..<offset])
        }
    }

    #if DEBUG
        #Preview("Release Navigator") {
            let selection = ReleaseCalendarSelection(anchor: ReleaseCalendarPreviewFixtures.day)
            ReleaseCalendarNavigator(
                selection: selection,
                schedule: ReleaseCalendarSchedule(ReleaseCalendarPreviewFixtures.events, selection: selection),
                showsIndex: true, onSelect: { _ in }
            )
            .prismediaScreenBackground()
        }
    #endif
#endif
