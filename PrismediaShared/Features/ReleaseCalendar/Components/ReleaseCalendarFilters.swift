import SwiftUI

#if os(iOS) || os(macOS)
    struct ReleaseCalendarFilters: View {
        @Binding var selection: ReleaseCalendarSelection
        let events: [ReleaseCalendarEvent]

        var body: some View {
            VStack(alignment: .leading, spacing: PrismediaSpacing.medium) {
                Picker("Calendar view", selection: Binding(
                    get: { selection.period },
                    set: { selection.switchPeriod(to: $0) }
                )) {
                    ForEach(ReleaseCalendarPeriod.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                HStack(spacing: PrismediaSpacing.medium) {
                    PrismediaFilterField(label: "Search titles", prompt: "Search releases", text: $selection.search)
                    PrismediaButton("Filters", systemImage: hasFilters
                        ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease",
                        form: .actionIcon, menuContent: {
                            Picker("Media", selection: $selection.media) {
                                Text("All Media").tag(EntityKind?.none)
                                ForEach(kinds, id: \.self) { kind in
                                    Label(kind.displayLabel, systemImage: SearchHubKindCatalog.systemImage(for: kind))
                                        .tag(Optional(kind))
                                }
                            }
                            Picker("Milestone", selection: $selection.milestone) {
                                Text("All Milestones").tag(EntityDateType?.none)
                                ForEach(milestones, id: \.self) { Text($0.displayName).tag(Optional($0)) }
                            }
                            if hasFilters {
                                Button("Clear Filters", systemImage: "xmark") {
                                    selection.media = nil
                                    selection.milestone = nil
                                }
                            }
                        })
                }
                if hasFilters {
                    Text([selection.media?.displayLabel, selection.milestone?.displayName]
                        .compactMap { $0 }.joined(separator: " · "))
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(PrismediaColor.textSecondary)
                }
            }
            .onChange(of: selection.search) { selection.selectedDay = nil }
            .onChange(of: selection.media) { selection.selectedDay = nil }
            .onChange(of: selection.milestone) { selection.selectedDay = nil }
        }

        private var hasFilters: Bool { selection.media != nil || selection.milestone != nil }

        private var kinds: [EntityKind] {
            var kinds = Set(events.map(\.kind))
            if let kind = selection.media { kinds.insert(kind) }
            return kinds.sorted { $0.displayLabel.localizedStandardCompare($1.displayLabel) == .orderedAscending }
        }

        private var milestones: [EntityDateType] {
            var types = Set(events.map(\.dateType))
            if let milestone = selection.milestone { types.insert(milestone) }
            return types.sorted { $0.milestoneOrder < $1.milestoneOrder }
        }
    }

    #if DEBUG
        #Preview("Release Filters") {
            @Previewable @State var selection = ReleaseCalendarSelection(media: .movie)
            ReleaseCalendarFilters(selection: $selection, events: ReleaseCalendarPreviewFixtures.events)
                .padding()
                .prismediaScreenBackground()
        }
    #endif
#endif
