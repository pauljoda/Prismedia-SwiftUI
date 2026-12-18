import SwiftUI

struct ConsumptionStatisticsView: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Binding private var selection: ActivitySelection
    @Binding private var navigationPath: [EntityLink]
    @State private var snapshot = ConsumptionStatisticsSnapshot()
    @State private var timeframe = StatisticsTimeframe.year
    @State private var eventFilter = StatisticsEventFilter.all
    @State private var kindFilter: EntityKind?
    @State private var loadedFilterKey: String?

    private let loader: any PersonalActivityLoading
    private let service: ConsumptionStatisticsService
    private let detailDependencies: EntityDetailDependencies
    private let referenceDate: Date?
    private var now: Date { referenceDate ?? Date() }

    init(
        loader: any PersonalActivityLoading,
        selection: Binding<ActivitySelection> = .constant(ActivitySelection()),
        detailDependencies: EntityDetailDependencies,
        navigationPath: Binding<[EntityLink]> = .constant([]),
        now: Date? = nil
    ) {
        self.loader = loader
        _selection = selection
        _navigationPath = navigationPath
        service = ConsumptionStatisticsService(loader: loader)
        self.detailDependencies = detailDependencies
        referenceDate = now
    }

    var body: some View {
        NavigationStack(path: $navigationPath) {
            VStack(spacing: 0) {
                Picker("Your Activity", selection: Binding(
                    get: { selection.section },
                    set: { selection = ActivitySelection(section: $0) }
                )) {
                    ForEach(ActivitySection.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, PrismediaSpacing.large)
                .padding(.vertical, PrismediaSpacing.small)
                if selection.section != .stats {
                    ActivityFeed(
                        selection: $selection,
                        service: ContinueService(loader: loader, dependencies: detailDependencies),
                        onNavigate: { navigationPath.append($0) }
                    )
                    .id(selection.section)
                } else {
                    statistics
                        .refreshable {
                            await PrismediaRefreshAction.perform { _ = await reload(preservingContent: true) }
                        }
                        .task(id: filterKey) {
                            if await reload(preservingContent: loadedFilterKey == filterKey) {
                                loadedFilterKey = filterKey
                            }
                        }
                }
            }
            .prismediaScreenBackground()
            .navigationTitle("Your Activity")
            .prismediaInlineNavigationTitle()
            .prismediaEntityDestinations(dependencies: detailDependencies)
        }
        .accessibilityIdentifier("shell.stats")
    }

    @ViewBuilder
    private var statistics: some View {
        if snapshot.state == .idle || snapshot.state == .loading {
            PrismediaLoadingView("Loading consumption history…")
        } else if usesListPane, snapshot.state == .content, let response = snapshot.response {
            PrismediaWidePanes {
                statisticsColumn {
                    filters
                    summary
                    activityCharts(response)
                }
            } secondary: {
                statisticsColumn {
                    entityLists(response)
                }
            } combined: {
                singleColumn
            }
        } else {
            singleColumn
        }
    }

    private var singleColumn: some View {
        statisticsColumn {
            filters
            summary
            stateContent
        }
    }

    private func statisticsColumn<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: PrismediaSpacing.extraExtraLarge) {
                content()
            }
            .padding(PrismediaSpacing.large)
        }
    }

    /// Regular width puts the top entities and recent events in their own pane
    /// beside the metrics wherever the page is wider than tall.
    private var usesListPane: Bool {
        #if os(iOS)
            horizontalSizeClass == .regular
        #else
            false
        #endif
    }

    @ViewBuilder
    private func activityCharts(_ response: ConsumptionStatisticsResponse) -> some View {
        ActivityChart(buckets: response.dailyEvents, now: now) { day in
            selection = ActivitySelection(section: .history, media: kindFilter, event: eventFilter, day: day)
        }
        if !response.kindBreakdown.isEmpty { kindBreakdown(response.kindBreakdown) }
        if !response.rhythm.isEmpty { consumptionRhythm(response.rhythm) }
    }

    @ViewBuilder
    private func entityLists(_ response: ConsumptionStatisticsResponse) -> some View {
        if !response.topEntities.isEmpty {
            entityList(title: "Top Titles", entities: response.topEntities)
        }
        if !response.recentEvents.isEmpty {
            recentEvents(response.recentEvents)
        }
    }

    private var filters: some View {
        VStack(alignment: .leading, spacing: PrismediaSpacing.medium) {
            Picker("Timeframe", selection: $timeframe) {
                ForEach(StatisticsTimeframe.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)

            HStack {
                Picker("Events", selection: $eventFilter) {
                    ForEach(StatisticsEventFilter.allCases) { Text($0 == .all ? "All Events" : $0.rawValue).tag($0) }
                }
                .pickerStyle(.menu)
                .buttonStyle(.glass)

                Spacer()

                Picker("Media", selection: $kindFilter) {
                    Text("All Media").tag(EntityKind?.none)
                    ForEach(ActivitySelection.kinds, id: \.rawValue) { kind in
                        Text(SearchHubCatalog.sectionTitle(for: kind)).tag(Optional(kind))
                    }
                }
                .pickerStyle(.menu)
                .buttonStyle(.glass)
            }
        }
    }

    @ViewBuilder
    private var summary: some View {
        if let response = snapshot.response, snapshot.state == .content {
            ActivitySummary(response: response, showsTime: eventFilter == .all)
        }
    }

    @ViewBuilder
    private var stateContent: some View {
        switch snapshot.state {
        case .idle, .loading:
            PrismediaLoadingView("Loading consumption history…")
        case .empty:
            ContentUnavailableView(
                "No Activity Yet",
                systemImage: "clock.arrow.circlepath",
                description: Text("Opening, viewing, listening, reading, completing, and skipping media will appear here.")
            )
            .frame(maxWidth: .infinity, minHeight: 260)
        case .failed:
            ContentUnavailableView {
                Label("Couldn’t Load Stats", systemImage: "wifi.exclamationmark")
            } actions: {
                Button("Try Again") {
                    Task {
                        _ = await reload(preservingContent: true)
                    }
                }
            }
        case .content:
            if let response = snapshot.response {
                activityCharts(response)
                entityLists(response)
            }
        }
    }

    private func entityList(
        title: String,
        entities: [ConsumptionStatisticsEntity]
    ) -> some View {
        VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
            Text(title).font(.title3.bold()).padding(.bottom, PrismediaSpacing.extraSmall)
            ForEach(Array(entities.enumerated()), id: \.element.id) { index, entity in
                if let item = snapshot.thumbnailsByID[entity.id] {
                    NavigationLink(value: EntityLink(thumbnail: item)) {
                        statisticRow(
                            item: item,
                            leading: "\(index + 1)",
                            trailing:
                                entity.activeSeconds > 0
                                ? "\(entity.accessedCount) opened · \(DurationPresentation.activity(entity.activeSeconds)) spent"
                                : "\(entity.accessedCount) opened · \(entity.completedCount) completed · \(entity.skippedCount) skips"
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func recentEvents(_ events: [ConsumptionStatisticsEvent]) -> some View {
        VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
            Button {
                selection = ActivitySelection(section: .history, media: kindFilter, event: eventFilter)
            } label: {
                Label("History", systemImage: "clock.arrow.circlepath").font(.title3.bold())
            }
            .buttonStyle(.plain)
            ForEach(events.prefix(5)) { event in
                if let item = snapshot.thumbnailsByID[event.entityID] {
                    NavigationLink(value: EntityLink(thumbnail: item)) {
                        statisticRow(
                            item: item,
                            leading: eventLabel(event.kind),
                            trailing: event.occurredAt.formatted(.relative(presentation: .named))
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func statisticRow(
        item: EntityThumbnail,
        leading: String,
        trailing: String
    ) -> some View {
        HStack(spacing: PrismediaSpacing.medium) {
            Text(leading)
                .font(.caption.bold().monospacedDigit())
                .foregroundStyle(PrismediaColor.accent)
                .frame(minWidth: 34)
            DashboardActivityArtwork(item: item, height: 64).frame(width: 56)
            VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
                Text(item.title).font(.headline)
                Text(trailing).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: "chevron.forward").font(.caption).foregroundStyle(.tertiary)
        }
        .padding(.vertical, PrismediaSpacing.small)
        .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
        .contentShape(Rectangle())
    }

    private func kindBreakdown(_ slices: [ConsumptionStatisticsKindSlice]) -> some View {
        VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
            Text("Media Breakdown").font(.title3.bold()).padding(.bottom, PrismediaSpacing.extraSmall)
            ForEach(slices) { slice in
                HStack(spacing: PrismediaSpacing.medium) {
                    Image(systemName: SearchHubKindCatalog.systemImage(for: slice.kind))
                        .foregroundStyle(PrismediaColor.entityAccent(for: slice.kind))
                        .frame(width: 24)
                    VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
                        Text(SearchHubCatalog.sectionTitle(for: slice.kind))
                            .font(.headline)
                        Text(
                            slice.activeSeconds > 0
                            ? "\(slice.accessedCount) opened · \(slice.completedCount) completed · \(DurationPresentation.activity(slice.activeSeconds)) spent"
                            : "\(slice.accessedCount) opened · \(slice.completedCount) completed · \(slice.skippedCount) skips"
                        )
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                .padding(.vertical, PrismediaSpacing.small)
            }
        }
    }

    private func consumptionRhythm(_ cells: [ConsumptionStatisticsRhythmCell]) -> some View {
        let busiest = cells.sorted { lhs, rhs in
            if lhs.totalEvents == rhs.totalEvents { return lhs.hour < rhs.hour }
            return lhs.totalEvents > rhs.totalEvents
        }.prefix(8)
        return VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
            Text("Busiest Hours").font(.title3.bold()).padding(.bottom, PrismediaSpacing.extraSmall)
            ForEach(Array(busiest)) { cell in
                HStack {
                    Text("\(weekdayName(cell.dayOfWeek)) · \(hourLabel(cell.hour))")
                    Spacer()
                    Text("\(cell.totalEvents) events")
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, PrismediaSpacing.extraSmall)
            }
        }
    }

    private func eventLabel(_ kind: ConsumptionEventKind) -> String {
        switch kind {
        case .accessed: "Opened"
        case .completed: "Completed"
        case .skipped: "Skipped"
        default: "Activity"
        }
    }

    private func weekdayName(_ day: Int) -> String {
        let symbols = Calendar(identifier: .gregorian).shortWeekdaySymbols
        guard symbols.indices.contains(day) else { return "Day \(day)" }
        return symbols[day]
    }

    private func hourLabel(_ hour: Int) -> String {
        let boundedHour = min(23, max(0, hour))
        let date = Calendar(identifier: .gregorian).date(
            bySettingHour: boundedHour,
            minute: 0,
            second: 0,
            of: now
        ) ?? now
        return date.formatted(date: .omitted, time: .shortened)
    }

    private var filterKey: String {
        "\(timeframe.rawValue)|\(eventFilter.rawValue)|\(kindFilter?.rawValue ?? "all")"
    }

    @discardableResult
    private func reload(
        preservingContent: Bool
    ) async -> Bool {
        let to = now
        let from =
            timeframe.days.flatMap {
                Calendar(identifier: .gregorian).date(byAdding: .day, value: -$0, to: to)
            } ?? Date(timeIntervalSince1970: 0)
        let query = ConsumptionStatisticsQuery(
            from: from,
            to: to,
            kind: kindFilter,
            eventKind: eventFilter.kind
        )
        if !preservingContent || snapshot.state == .idle {
            snapshot.state = .loading
        }
        let loaded = await service.load(query)
        guard !Task.isCancelled else { return false }
        snapshot = loaded
        return true
    }

}

#if DEBUG

    #Preview("Consumption Stats") {
        @Previewable @State var selection = ActivitySelection()
        PreviewShell(signedIn: true) {
            ConsumptionStatisticsView(
                loader: StatisticsPreviewLoader(),
                selection: $selection,
                detailDependencies: .statisticsPreview,
                now: Date(timeIntervalSince1970: 1_752_201_600)
            )
        }
    }
#endif
