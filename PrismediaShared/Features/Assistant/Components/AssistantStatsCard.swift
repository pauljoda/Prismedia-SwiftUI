import SwiftUI

/// Time spent watching, listening and reading, with what most of it went to. Each bar is as long as
/// its share of the longest one, in the paper of its kind.
struct AssistantStatsCard: View {
    let stats: AssistantStats
    let service: (any AssistantServicing)?
    let actions: AssistantChatActions
    @State private var items: [UUID: EntityThumbnail] = [:]
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .subheadline) private var artworkHeight: CGFloat = 44
    @ScaledMetric(relativeTo: .caption) private var totalWidth: CGFloat = 96

    var body: some View {
        let top = Array(stats.current.top.filter { $0.seconds > 0 }.prefix(Self.shown))
        let longest = top.map(\.seconds).max() ?? 1
        VStack(alignment: .leading, spacing: PrismediaSpacing.medium) {
            if let days {
                Text(days)
                    .font(PrismediaTypography.numericCaption)
                    .foregroundStyle(PrismediaColor.textSecondary)
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: totalWidth), spacing: PrismediaSpacing.small, alignment: .topLeading)],
                      alignment: .leading, spacing: PrismediaSpacing.medium) {
                total(String(localized: "Watching"), systemImage: "eye", kind: .video,
                      now: stats.current.viewingSeconds, before: stats.before?.viewingSeconds)
                total(String(localized: "Listening"), systemImage: "headphones", kind: .audioTrack,
                      now: stats.current.listeningSeconds, before: stats.before?.listeningSeconds)
                total(String(localized: "Reading"), systemImage: "book", kind: .book,
                      now: stats.current.readingSeconds, before: stats.before?.readingSeconds)
            }
            if !top.isEmpty {
                Divider()
                ForEach(top) { entry in
                    Button { actions.open(entry.id, entry.entityKind) } label: { row(entry, longest: longest) }
                        .buttonStyle(.plain)
                }
            }
        }
        .padding(PrismediaSpacing.medium)
        .frame(maxWidth: .infinity, alignment: .leading)
        .prismediaCard()
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Activity"))
        .task(id: top) {
            let ids = top.filter { $0.entityKind != .tag }.map(\.id)
            guard !ids.isEmpty, let service, let fetched = try? await service.thumbnails(ids: ids), !Task.isCancelled else { return }
            for item in fetched where ids.contains(item.id) { items[item.id] = item }
        }
    }

    private static let shown = 5

    /// The days are calendar days as written, so they are read and shown in one fixed time zone.
    private var days: String? {
        let day = Date.ISO8601FormatStyle().year().month().day()
        guard let from = try? Date(stats.from, strategy: day), let to = try? Date(stats.to, strategy: day), from <= to else { return nil }
        guard from < to else { return from.formatted(Date.FormatStyle(date: .abbreviated, timeZone: .gmt)) }
        return (from..<to).formatted(Date.IntervalFormatStyle(date: .abbreviated, timeZone: .gmt))
    }

    @ViewBuilder
    private func total(_ title: String, systemImage: String, kind: EntityKind, now: Double, before: Double?) -> some View {
        if now > 0 {
            VStack(alignment: .leading, spacing: PrismediaSpacing.extraExtraSmall) {
                HStack(spacing: PrismediaSpacing.extraSmall) {
                    Image(systemName: systemImage).foregroundStyle(PrismediaPaper.paper(for: kind).bright)
                    Text(title).foregroundStyle(PrismediaColor.textSecondary)
                }
                .font(PrismediaTypography.caption)
                Text(DurationPresentation.activity(now))
                    .font(PrismediaTypography.sectionTitle.monospacedDigit())
                    .foregroundStyle(PrismediaColor.textPrimary)
                if let before, before > 0 {
                    Text("\(DurationPresentation.activity(before)) before")
                        .font(PrismediaTypography.numericCaption)
                        .foregroundStyle(PrismediaColor.textSecondary)
                }
            }
            .accessibilityElement(children: .combine)
        }
    }

    private func row(_ entry: AssistantStatsEntry, longest: Double) -> some View {
        let heading = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: PrismediaSpacing.extraExtraSmall))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: PrismediaSpacing.small))
        return HStack(spacing: PrismediaSpacing.medium) {
            if entry.entityKind != .tag {
                DashboardActivityArtwork(
                    item: items[entry.id] ?? EntityThumbnail(id: entry.id, kind: entry.entityKind, title: entry.title),
                    height: artworkHeight
                )
                .frame(width: artworkHeight, alignment: .leading)
            }
            VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
                heading {
                    Text(entry.title)
                        .font(PrismediaTypography.metadata)
                        .foregroundStyle(PrismediaColor.textPrimary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(DurationPresentation.activity(entry.seconds))
                        .font(PrismediaTypography.numericCaption)
                        .foregroundStyle(PrismediaColor.textSecondary)
                        .fixedSize()
                }
                GeometryReader { geometry in
                    Rectangle()
                        .fill(PrismediaPaper.paper(for: entry.entityKind).bright)
                        .frame(width: geometry.size.width * max(0.02, entry.seconds / longest))
                }
                .frame(height: 6)
                .accessibilityHidden(true)
            }
        }
        .frame(maxWidth: .infinity, minHeight: PrismediaLayout.minimumHitTarget, alignment: .leading)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

#if DEBUG
    #Preview("Activity totals") {
        PreviewShell(signedIn: true) {
            AssistantStatsCard(stats: AssistantPreviewFixtures.stats, service: AssistantPreviewFixtures.Service(), actions: .inert)
                .padding()
        }
    }

    #Preview("Activity totals · Accessibility") {
        PreviewShell(signedIn: true) {
            ScrollView {
                AssistantStatsCard(stats: AssistantPreviewFixtures.stats, service: AssistantPreviewFixtures.Service(), actions: .inert)
                    .padding()
            }
        }
        .environment(\.dynamicTypeSize, .accessibility3)
    }
#endif
