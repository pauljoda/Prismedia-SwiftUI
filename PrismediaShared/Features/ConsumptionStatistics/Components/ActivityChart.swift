import SwiftUI

/// Sparse daily buckets represent active days. Pick one to inspect its totals or jump to the events.
struct ActivityChart: View {
    let buckets: [ConsumptionStatisticsBucket]
    let now: Date
    let openDay: (DateInterval) -> Void
    @State private var selected: String?

    var body: some View {
        let recent = buckets.suffix(7)
        let maximum = max(1, recent.map(\.totalCount).max() ?? 1)
        if let current = recent.first(where: { $0.id == selected }) ?? recent.last {
            VStack(alignment: .leading, spacing: PrismediaSpacing.medium) {
                Text("Recent Active Days").font(.title3.bold())
                HStack(alignment: .bottom, spacing: 0) {
                    ForEach(recent) { bucket in
                        Button {
                            selected = bucket.id
                        } label: {
                            VStack(spacing: PrismediaSpacing.small) {
                                Text("\(bucket.totalCount)").font(.caption.monospacedDigit())
                                RoundedRectangle(cornerRadius: PrismediaRadius.badge)
                                    .fill(bucket == current ? PrismediaPaper.neutral.bright : PrismediaColor.strongControlFill)
                                    .frame(maxWidth: 56)
                                    .frame(height: max(PrismediaLayout.selectionBorder, 78 * CGFloat(bucket.totalCount) / CGFloat(maximum)))
                                    .padding(.horizontal, PrismediaSpacing.extraSmall)
                                if let day = interval(for: bucket) {
                                    Text(day.start, format: .dateTime.month(.twoDigits).day())
                                        .font(.caption2.monospacedDigit())
                                }
                            }
                            .frame(maxWidth: .infinity, minHeight: 128, alignment: .bottom)
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(CalendarDayPresentation.label(for: bucket.date, relativeTo: now))
                        .accessibilityValue("\(bucket.totalCount) events")
                        .accessibilityAddTraits(bucket == current ? .isSelected : [])
                    }
                }
                Divider()
                Button {
                    if let day = interval(for: current) { openDay(day) }
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
                            Text(CalendarDayPresentation.label(for: current.date, relativeTo: now))
                                .font(.headline)
                            Text(summary(current)).font(.subheadline).foregroundStyle(.secondary)
                        }
                        .multilineTextAlignment(.leading)
                        Spacer()
                        if current.totalCount > 0 {
                            Image(systemName: "chevron.forward").foregroundStyle(.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: PrismediaLayout.minimumHitTarget)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .disabled(current.totalCount == 0)
                .accessibilityHint("Open this day in History")
            }
            .padding(PrismediaSpacing.large)
            .background(PrismediaColor.elevatedContentBackground, in: .rect(cornerRadius: PrismediaRadius.card))
        }
    }

    private func summary(_ bucket: ConsumptionStatisticsBucket) -> String {
        var parts = ["\(bucket.accessedCount) opened", "\(bucket.completedCount) completed", "\(bucket.skippedCount) skips"]
        if bucket.activeSeconds > 0 { parts.append(DurationPresentation.activity(bucket.activeSeconds)) }
        return parts.joined(separator: " · ")
    }

    private func interval(for bucket: ConsumptionStatisticsBucket) -> DateInterval? {
        let calendar = Calendar(identifier: .gregorian)
        let parts = bucket.date.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3, let date = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
        else { return nil }
        return calendar.dateInterval(of: .day, for: date)
    }
}

#if DEBUG
    #Preview("Daily events") {
        ActivityChart(
            buckets: (1...7).map { day in
                ConsumptionStatisticsBucket(
                    date: "2026-09-0\(day)", accessedCount: day, completedCount: 1, skippedCount: 0,
                    activeSeconds: 1800, viewingSeconds: 1800, listeningSeconds: 0, readingSeconds: 0
                )
            },
            now: .now, openDay: { _ in }
        )
        .preferredColorScheme(.dark)
    }
#endif
