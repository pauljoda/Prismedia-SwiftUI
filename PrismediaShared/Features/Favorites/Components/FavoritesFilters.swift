import SwiftUI

#if os(iOS) || os(macOS)
    struct FavoritesFilters: View {
        @Binding var selection: FavoritesSelection

        var body: some View {
            VStack(alignment: .leading, spacing: PrismediaSpacing.medium) {
                Picker("View", selection: Binding(get: { selection.section }, set: { selection.select($0) })) {
                    ForEach(FavoritesTab.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                if selection.section != .discover {
                    HStack(spacing: PrismediaSpacing.medium) {
                        PrismediaFilterField(
                            label: "Search titles",
                            prompt: selection.section == .favorites ? "Search favorites" : "Search rated titles",
                            text: $selection.search
                        )
                        PrismediaButton("Filters", systemImage: selection.isFiltered
                            ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease",
                            form: .actionIcon, menuContent: { filters })
                        PrismediaButton("Sort", systemImage: "arrow.up.arrow.down", form: .actionIcon, menuContent: {
                            Picker("Sort", selection: $selection.sort) {
                                ForEach(FavoritesOrder.allCases, id: \.self) { order in
                                    if order != .recent || selection.section == .favorites {
                                        Text(order.rawValue).tag(order)
                                    }
                                }
                            }
                        })
                    }
                    if selection.isFiltered {
                        Button { selection.clearFilters() } label: {
                            Label(filterSummary, systemImage: "xmark.circle.fill")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(PrismediaColor.textSecondary)
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint("Clears media, rating and availability filters")
                    }
                }
            }
        }

        @ViewBuilder
        private var filters: some View {
            Menu("Media", systemImage: "square.grid.2x2") {
                Picker("Media", selection: $selection.kind) {
                    Text("All Media").tag(EntityKind?.none)
                    ForEach(kinds) { kind in
                        Label(kind.groupLabel, systemImage: kind.thumbnailFallbackSystemImage).tag(Optional(kind))
                    }
                }
            }
            Menu("Rating", systemImage: "star") {
                Picker("Rating", selection: $selection.minimumRating) {
                    Text("Any Rating").tag(Int?.none)
                    ForEach((1...5).reversed(), id: \.self) { value in
                        Text(value == 5 ? "5 stars" : "\(value) stars and up").tag(Optional(value))
                    }
                }
            }
            Picker("Availability", selection: $selection.hasFile) {
                Text("All Availability").tag(Bool?.none)
                Text("On Disk").tag(Optional(true))
                Text("Missing Files").tag(Optional(false))
            }
            if selection.isFiltered {
                Button("Clear Filters", systemImage: "xmark") { selection.clearFilters() }
            }
        }

        private var kinds: [EntityKind] {
            generatedEntityKindDefinitions.keys.sorted {
                $0.groupLabel.localizedStandardCompare($1.groupLabel) == .orderedAscending
            }
        }

        private var filterSummary: String {
            let values: [String?] = [
                selection.kind?.groupLabel,
                selection.minimumRating.map { $0 == 5 ? "5 stars" : "\($0) stars and up" },
                selection.hasFile.map { $0 ? "On Disk" : "Missing Files" }
            ]
            return values.compactMap { $0 }.joined(separator: " · ")
        }
    }

    #if DEBUG
        #Preview("Personal library filters") {
            FavoritesFilters(selection: .constant(FavoritesSelection(minimumRating: 4, hasFile: true)))
                .padding()
        }
    #endif
#endif
