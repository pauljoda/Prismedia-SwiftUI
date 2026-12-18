import SwiftUI

struct ActivitySummary: View {
    let response: ConsumptionStatisticsResponse
    let showsTime: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: PrismediaSpacing.large) {
            if showsTime && response.activeSeconds > 0 {
                Text("Time Spent")
                    .font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
                Text(DurationPresentation.activity(response.activeSeconds))
                    .font(.largeTitle.bold().monospacedDigit())
                    .padding(.top, -PrismediaSpacing.medium)
                GeometryReader { geometry in
                    HStack(spacing: 0) {
                        share(.movie, response.viewingSeconds, geometry.size.width)
                        share(.book, response.readingSeconds, geometry.size.width)
                        share(.audioTrack, response.listeningSeconds, geometry.size.width)
                    }
                }
                .frame(height: PrismediaSpacing.small)
                .clipShape(Capsule())
                .accessibilityHidden(true)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: PrismediaSpacing.small)],
                          spacing: PrismediaSpacing.medium) {
                    duration("Viewing", kind: .movie, seconds: response.viewingSeconds)
                    duration("Reading", kind: .book, seconds: response.readingSeconds)
                    duration("Listening", kind: .audioTrack, seconds: response.listeningSeconds)
                }
                Divider()
            }
            // Keep the four counts in balanced rows even between phone and tablet widths.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: PrismediaSpacing.large) {
                    startsAndFinishes
                    skipsAndTitles
                }
                Grid(horizontalSpacing: PrismediaSpacing.large, verticalSpacing: PrismediaSpacing.medium) {
                    GridRow { startsAndFinishes }
                    GridRow { skipsAndTitles }
                }
                VStack(spacing: PrismediaSpacing.medium) {
                    startsAndFinishes
                    skipsAndTitles
                }
            }
        }
        .padding(PrismediaSpacing.large)
        .background(PrismediaColor.elevatedContentBackground, in: .rect(cornerRadius: PrismediaRadius.card))
    }

    @ViewBuilder
    private var startsAndFinishes: some View {
        count("Opened", response.accessedCount)
        count("Completed", response.completedCount)
    }

    @ViewBuilder
    private var skipsAndTitles: some View {
        count("Skips", response.skippedCount)
        count("Titles", response.distinctEntityCount)
    }

    private func count(_ title: String, _ value: Int) -> some View {
        HStack(spacing: PrismediaSpacing.small) {
            Text(title).font(.subheadline).foregroundStyle(.secondary)
            Spacer(minLength: 0)
            Text(value, format: .number).font(.headline.monospacedDigit())
        }
        .accessibilityElement(children: .combine)
    }

    private func share(_ kind: EntityKind, _ seconds: Double, _ width: CGFloat) -> some View {
        Rectangle()
            .fill(PrismediaColor.entityAccent(for: kind))
            .frame(width: width * seconds / response.activeSeconds)
    }

    @ViewBuilder
    private func duration(_ title: String, kind: EntityKind, seconds: Double) -> some View {
        if seconds > 0 {
            VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
                HStack(spacing: PrismediaSpacing.extraSmall) {
                    Circle().fill(PrismediaColor.entityAccent(for: kind)).frame(width: 8, height: 8)
                    Text(title).font(.caption.weight(.medium)).foregroundStyle(.secondary)
                }
                Text(DurationPresentation.activity(seconds)).font(.headline.monospacedDigit())
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        }
    }
}

#if DEBUG
    #Preview("Time by medium") {
        @Previewable @State var sample: ConsumptionStatisticsResponse?
        Group {
            if let sample { ActivitySummary(response: sample, showsTime: true) }
        }
        .preferredColorScheme(.dark)
        .task { sample = try? await StatisticsPreviewLoader().loadStatistics(.init(from: .distantPast, to: .now)) }
    }
#endif
