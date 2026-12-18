import SwiftUI

#if os(iOS) || os(macOS)
    struct ReleaseCalendarMonthHeader: View {
        let period: ReleaseCalendarPeriod
        let anchor: Date
        let interval: DateInterval
        let isDisabled: Bool
        let onMove: (Int) -> Void

        var body: some View {
            PrismediaGlassButtonGroup(spacing: PrismediaSpacing.medium) {
                PrismediaButton("Previous \(unit)", systemImage: "chevron.backward", form: .actionIcon) { onMove(-1) }
                    .accessibilityIdentifier("release-calendar.previous-\(unit)")
                Text(title)
                    .font(.title3.bold())
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("release-calendar.month")
                PrismediaButton("Next \(unit)", systemImage: "chevron.forward", form: .actionIcon) { onMove(1) }
                    .accessibilityIdentifier("release-calendar.next-\(unit)")
            }
            .disabled(isDisabled)
        }

        private var unit: String { period == .upcoming ? "30 days" : period.rawValue.lowercased() }

        private var title: String {
            if period == .month { return anchor.formatted(.dateTime.month(.wide).year()) }
            return (interval.start..<interval.end).formatted(.interval.month(.abbreviated).day().year())
        }
    }

    #if DEBUG
        #Preview("Release Calendar Navigation") {
            ReleaseCalendarMonthHeader(
                period: .week, anchor: .now, interval: ReleaseCalendarPeriod.week.interval(containing: .now),
                isDisabled: false, onMove: { _ in }
            )
            .background(PrismediaBackdrop())
            .preferredColorScheme(.dark)
        }
    #endif
#endif
