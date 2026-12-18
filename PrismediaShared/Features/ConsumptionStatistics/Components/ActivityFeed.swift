import SwiftUI

/// History and Continue share filters and rows, but page events by offset and titles by cursor.
struct ActivityFeed: View {
    @Binding var selection: ActivitySelection
    let service: ContinueService
    let onNavigate: (EntityLink) -> Void
    @State private var page = ActivityPage()
    @State private var loading = true
    @State private var failed = false
    @State private var requestID = UUID()
    @Environment(\.dynamicTypeSize) private var typeSize

    private var history: Bool { selection.section == .history }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: PrismediaSpacing.large) {
                filters
                if history {
                    let calendar = Calendar.current
                    let days = Dictionary(grouping: page.entries) { entry in
                        calendar.startOfDay(for: entry.event?.occurredAt ?? .distantPast)
                    }
                    ForEach(days.keys.sorted(by: >), id: \.self) { day in
                        Section {
                            rows(days[day] ?? [])
                        } header: {
                            Text(dayLabel(day)).font(.title3.bold()).accessibilityAddTraits(.isHeader)
                        }
                    }
                } else {
                    rows(page.entries)
                }
                if loading {
                    ProgressView().frame(maxWidth: .infinity)
                } else if failed {
                    ContentUnavailableView {
                        Label("Couldn’t Load Activity", systemImage: "wifi.exclamationmark")
                    } actions: {
                        Button("Try Again") { Task { await load(more: page.hasMore) } }
                    }
                } else if page.entries.isEmpty {
                    emptyState
                }
                if page.hasMore && !failed && !loading {
                    PrismediaButton("Load More", systemImage: "chevron.down", form: .fill) {
                        Task { await load(more: true) }
                    }
                }
            }
            .padding(PrismediaSpacing.large)
        }
        .refreshable { await load() }
        .task(id: selection) {
            requestID = UUID()
            page = ActivityPage()
            loading = true
            if !selection.term.isEmpty {
                do { try await Task.sleep(for: .milliseconds(280)) } catch { return }
            }
            await load()
        }
    }

    private func rows(_ entries: [ActivityEntry]) -> some View {
        LazyVGrid(
            columns: [GridItem(
                typeSize.isAccessibilitySize ? .flexible() : .adaptive(minimum: PrismediaLayout.listColumnMinimumWidth),
                spacing: PrismediaSpacing.medium
            )],
            spacing: PrismediaSpacing.medium
        ) {
            ForEach(entries) { entry in
                ActivityRow(
                    entry: entry, service: service, dismissed: selection.dismissed,
                    onNavigate: onNavigate,
                    onChanged: {
                        page.entries.removeAll { $0.id == entry.id }
                        // A dismissal shifts every later offset. Refresh before requesting another page.
                        if page.hasMore { Task { await load() } }
                    }
                )
            }
        }
    }

    private var filters: some View {
        VStack(alignment: .leading, spacing: PrismediaSpacing.medium) {
            HStack(spacing: PrismediaSpacing.medium) {
                #if os(iOS) || os(macOS)
                    PrismediaFilterField(
                        label: "Search titles", prompt: history ? "Search history" : "Search titles",
                        text: $selection.search
                    )
                #endif
                PrismediaButton("Filters", systemImage: "line.3.horizontal.decrease", form: .actionIcon, menuContent: {
                    Picker("Media", selection: $selection.media) {
                        Text("All Media").tag(EntityKind?.none)
                        ForEach(ActivitySelection.kinds, id: \.rawValue) { kind in
                            Label(SearchHubCatalog.sectionTitle(for: kind), systemImage: SearchHubKindCatalog.systemImage(for: kind))
                                .tag(Optional(kind))
                        }
                    }
                    if history {
                        Picker("Events", selection: $selection.event) {
                            ForEach(StatisticsEventFilter.allCases) { Text($0.rawValue).tag($0) }
                        }
                    }
                })
            }
            if !history {
                Picker("Continue", selection: $selection.dismissed) {
                    Text("In Progress").tag(false)
                    Text("Dismissed").tag(true)
                }
                .pickerStyle(.segmented)
                if selection.dismissed {
                    Text("Dismissing a title keeps your progress. Use its menu to restore it.")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
            }
            if !filterNames.isEmpty {
                Button {
                    selection.day = nil
                    selection.event = .all
                    selection.media = nil
                } label: {
                    Label(filterNames.joined(separator: " · "), systemImage: "xmark.circle")
                }
                .buttonStyle(.glass)
                .accessibilityHint("Clear filters")
            }
        }
    }

    private var filterNames: [String] {
        [
            selection.media.map { SearchHubCatalog.sectionTitle(for: $0) },
            selection.event != .all ? selection.event.rawValue : nil,
            selection.day.map { dayLabel($0.start) }
        ].compactMap { $0 }
    }

    private func dayLabel(_ day: Date) -> String {
        if Calendar.current.isDateInToday(day) { return String(localized: "Today") }
        if Calendar.current.isDateInYesterday(day) { return String(localized: "Yesterday") }
        return day.formatted(date: .abbreviated, time: .omitted)
    }

    @ViewBuilder
    private var emptyState: some View {
        if !selection.term.isEmpty || !filterNames.isEmpty {
            ContentUnavailableView("No Matches", systemImage: "magnifyingglass", description: Text("Try another title or clear the filters."))
        } else if history {
            ContentUnavailableView("No History Yet", systemImage: "clock.arrow.circlepath")
        } else if selection.dismissed {
            ContentUnavailableView("No Dismissed Titles", systemImage: "minus.circle")
        } else {
            ContentUnavailableView("Nothing in Progress", systemImage: "play.circle")
        }
    }

    private func load(more: Bool = false) async {
        let key = UUID()
        requestID = key
        let current = selection
        loading = true
        failed = false
        defer { if key == requestID { loading = false } }
        do {
            let result = try await PersonalActivityService(loader: service.loader)
                .load(current, after: more ? page : nil)
            guard key == requestID, current == selection, !Task.isCancelled else { return }
            if more { page.append(result) } else { page = result }
        } catch {
            if key == requestID && current == selection && !Task.isCancelled { failed = true }
        }
    }
}

#if DEBUG
    #Preview("History") {
        @Previewable @State var selection = ActivitySelection(section: .history)
        PreviewShell(signedIn: true) {
            ActivityFeed(
                selection: $selection,
                service: ContinueService(loader: StatisticsPreviewLoader(), dependencies: .statisticsPreview),
                onNavigate: { _ in }
            )
        }
    }
#endif
