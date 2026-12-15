import SwiftUI

struct SearchHubFilterControls: View {
    @Environment(\.dismiss) private var dismiss

    @Binding private var selection: SearchHubFilterState
    @State private var filters: SearchHubFilterState
    private let service: SearchHubService
    private typealias Status = PrismediaContractCodes.EntityListStatus

    init(filters: Binding<SearchHubFilterState>, service: SearchHubService) {
        _selection = filters
        _filters = State(initialValue: filters.wrappedValue)
        self.service = service
    }

    var body: some View {
        Form {
            Section {
                NavigationLink {
                    List {
                        let allSelected = filters.selectedKinds == SearchHubKindCatalog.allKinds
                        Button {
                            filters.selectedKinds = SearchHubKindCatalog.allKinds
                        } label: {
                            HStack {
                                Label("All Types", systemImage: "square.grid.2x2")
                                Spacer()
                                if allSelected {
                                    Image(systemName: "checkmark").accessibilityHidden(true)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .accessibilityAddTraits(allSelected ? .isSelected : [])
                        ForEach(SearchHubKindCatalog.kinds, id: \.self) { kind in
                            Button {
                                filters.chooseKind(kind)
                            } label: {
                                HStack {
                                    Label(SearchHubKindCatalog.label(for: kind), systemImage: SearchHubKindCatalog.systemImage(for: kind))
                                    Spacer()
                                    if !allSelected && filters.selectedKinds.contains(kind) {
                                        Image(systemName: "checkmark").accessibilityHidden(true)
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                            }
                            .accessibilityAddTraits(!allSelected && filters.selectedKinds.contains(kind) ? .isSelected : [])
                        }
                    }
                    .navigationTitle("Media Types")
                } label: {
                    LabeledContent("Media Types", value: filters.kindSummary)
                }

                Picker("Progress", selection: $filters.status) {
                    Text("Any").tag(String?.none)
                    Text(filters.progressLabels.new).tag(Optional(Status.unwatched))
                    Text("In Progress").tag(Optional(Status.inProgress))
                    Text(filters.progressLabels.finished).tag(Optional(Status.watched))
                }
                Picker("Runtime", selection: $filters.durationMaxSeconds) {
                    Text("Any").tag(Int?.none)
                    ForEach([30, 60, 90, 120, 150, 180], id: \.self) { minutes in
                        Text("Up to \(SearchHubFilterState.durationLabel(seconds: minutes * 60))")
                            .tag(Optional(minutes * 60))
                    }
                }
                Toggle("Favorites Only", isOn: $filters.favorite)
                Picker("Minimum Rating", selection: $filters.minimumRating) {
                    Text("Any Rating").tag(nil as Int?)
                    ForEach(1...5, id: \.self) { rating in
                        Text("\(rating) stars or more").tag(rating as Int?)
                    }
                }
                .pickerStyle(.menu)
            }

            SearchHubScopeFilters(filters: $filters, service: service)

            Section("Library Status") {
                Picker("Availability", selection: $filters.hasFile) {
                    Text("Any").tag(Bool?.none)
                    Text("On Disk").tag(Optional(true))
                    Text("No File").tag(Optional(false))
                }
                Picker("Organization", selection: $filters.organized) {
                    Text("Any").tag(Bool?.none)
                    Text("Organized").tag(Optional(true))
                    Text("Unorganized").tag(Optional(false))
                }
            }

            Section {
                Toggle("Starting Date", isOn: startingDateEnabled)
                if filters.dateFrom != nil {
                    #if os(tvOS)
                        Picker("From", selection: startingDate) {
                            ForEach(datePresets, id: \.self) { date in
                                Text(date, format: .dateTime.month().day().year())
                                    .tag(date)
                            }
                        }
                    #else
                        DatePicker(
                            "From",
                            selection: startingDate,
                            displayedComponents: .date
                        )
                    #endif
                }

                Toggle("Ending Date", isOn: endingDateEnabled)
                if filters.dateTo != nil {
                    #if os(tvOS)
                        Picker("Through", selection: endingDate) {
                            ForEach(datePresets, id: \.self) { date in
                                Text(date, format: .dateTime.month().day().year())
                                    .tag(date)
                            }
                        }
                    #else
                        DatePicker(
                            "Through",
                            selection: endingDate,
                            displayedComponents: .date
                        )
                    #endif
                }
            } header: {
                Text("Date Added")
            } footer: {
                Text("Date filters use the date an item was added to the Prismedia library.")
            }

            Section {
                Button("Reset All Filters", systemImage: "arrow.counterclockwise") {
                    filters.reset()
                }
                .disabled(filters.isDefault)
                .accessibilityHint("Clears all search criteria except your search text")
            }
        }
        .prismediaScreenBackground()
        .navigationTitle("Search Filters")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                PrismediaToolbarActionButton("Cancel", systemImage: "xmark") {
                    dismiss()
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                PrismediaToolbarActionButton("Apply", systemImage: "checkmark") {
                    selection = filters
                    dismiss()
                }
            }
        }
    }

    private var startingDateEnabled: Binding<Bool> {
        Binding(
            get: { filters.dateFrom != nil },
            set: { enabled in filters.setDateFrom(enabled ? filters.dateTo ?? Date() : nil) }
        )
    }

    private var endingDateEnabled: Binding<Bool> {
        Binding(
            get: { filters.dateTo != nil },
            set: { enabled in filters.setDateTo(enabled ? filters.dateFrom ?? Date() : nil) }
        )
    }

    private var startingDate: Binding<Date> {
        Binding(
            get: { filters.dateFrom ?? Date() },
            set: { filters.setDateFrom($0) }
        )
    }

    private var endingDate: Binding<Date> {
        Binding(
            get: { filters.dateTo ?? Date() },
            set: { filters.setDateTo($0) }
        )
    }

    #if os(tvOS)
        private var datePresets: [Date] {
            let calendar = Calendar.autoupdatingCurrent
            let today = calendar.startOfDay(for: Date())
            return [
                calendar.date(byAdding: .year, value: -1, to: today),
                calendar.date(byAdding: .month, value: -1, to: today),
                calendar.date(byAdding: .day, value: -7, to: today),
                today,
            ].compactMap { $0 }
        }
    #endif
}

#if DEBUG
    #Preview("Search Filters · Active") {
        @Previewable @State var filters = SearchHubFilterState(
            selectedKinds: [.movie, .videoSeries, .video],
            minimumRating: 4,
            dateFrom: Date(timeIntervalSince1970: 1_735_689_600)
        )
        NavigationStack {
            SearchHubFilterControls(filters: $filters, service: SearchHubService(loader: SearchHubPreviewLoader()))
        }
        .preferredColorScheme(.dark)
    }
#endif
