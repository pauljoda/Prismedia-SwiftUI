import SwiftUI

struct SearchHubSearchControls: View {
    @Binding var filters: SearchHubFilterState

    let usesRegularLayout: Bool

    var matchedKinds: Set<EntityKind> = []
    var pinService: SearchPinService? = nil
    var query = ""
    @State private var namingPin = false
    @State private var pins: [SearchPin] = []

    var body: some View {
        VStack(alignment: .leading, spacing: PrismediaSpacing.small) {
            HStack(alignment: usesRegularLayout ? .top : .center, spacing: PrismediaSpacing.medium) {
                controls
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let pinService {
                    PrismediaButton(
                        savedName == nil ? "Pin to Home" : "Pinned to Home",
                        systemImage: savedName == nil ? "pin" : "pin.fill",
                        form: .compactIcon
                    ) {
                        namingPin = true
                    }
                    .fixedSize()
                    .disabled(pinRestriction != nil || savedName != nil)
                    .accessibilityIdentifier("shell.search.pin")
                    .sheet(isPresented: $namingPin) {
                        SearchPinNameSheet(title: "Pin to Home", initialName: suggestedName) { name in
                            let pin = try await pinService.create(name: name, query: query, filters: filters)
                            pins.append(pin)
                        }
                    }
                }
            }
            if pinService != nil, let message = pinRestriction ?? savedName.map({ "“\($0)” pinned to Home." }) {
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .task {
            // Fetch once per visit, never per keystroke. An edit made during the request wins.
            guard let pinService else { return }
            let previous = pins
            if let current = try? await pinService.list(), !Task.isCancelled, previous == pins {
                pins = current
            }
        }
    }

    private var scope: Result<SearchPinCriteria, Error> {
        Result { try SearchPinCriteria(query: query, filters: filters) }
    }

    private var savedName: String? {
        guard case .success(let criteria) = scope else { return nil }
        return pins.first { $0.criteria == criteria }?.name
    }

    private var pinRestriction: String? {
        if case .failure(let error) = scope { return error.localizedDescription }
        return nil
    }

    private var suggestedName: String {
        if !query.isEmpty {
            var suggestion = ""
            for character in query {
                guard suggestion.utf16.count + character.utf16.count <= SearchPinRequest.nameLimit else { break }
                suggestion.append(character)
            }
            return suggestion
        }
        if let preset { return preset.title }
        if filters.selectedKinds.count == 1, let kind = filters.selectedKinds.first { return kind.groupLabel }
        return "My Search"
    }

    @ViewBuilder
    private var controls: some View {
        if filters.isDefault {
            SearchHubKindSelector(
                filters: $filters, usesRegularLayout: usesRegularLayout, matchedKinds: matchedKinds
            )
        } else {
            HStack(alignment: .firstTextBaseline, spacing: PrismediaSpacing.medium) {
                VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
                    Text(preset?.title ?? "Filtered Results")
                        .font(.title2.bold())
                        .accessibilityAddTraits(.isHeader)
                    Text(preset?.subtitle ?? filters.summary)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)
                Button("Reset") { filters.reset() }
                    .accessibilityHint("Clears every search filter")
                    .accessibilityIdentifier("shell.search.reset")
            }
        }
    }

    private var preset: SearchHubPreset? {
        SearchHubPreset.allCases.first { $0.filters == filters }
    }
}

#if DEBUG
    #Preview("Search Controls · Default") {
        @Previewable @State var filters = SearchHubFilterState()

        SearchHubSearchControls(
            filters: $filters,
            usesRegularLayout: true
        )
        .padding(PrismediaSpacing.extraLarge)
        .background(PrismediaBackdrop())
    }

    #Preview("Search Controls · Active Filters") {
        @Previewable @State var filters = SearchHubFilterState(
            selectedKinds: [.movie, .videoSeries],
            minimumRating: 4,
            dateFrom: Date(timeIntervalSince1970: 1_704_067_200)
        )

        SearchHubSearchControls(
            filters: $filters,
            usesRegularLayout: false
        )
        .padding(PrismediaSpacing.extraLarge)
        .background(PrismediaBackdrop())
    }

    #Preview("Search Controls · Accessibility") {
        @Previewable @State var filters = SearchHubFilterState()

        SearchHubSearchControls(
            filters: $filters,
            usesRegularLayout: false
        )
        .padding(PrismediaSpacing.extraLarge)
        .background(PrismediaBackdrop())
        .environment(\.dynamicTypeSize, .accessibility3)
    }
#endif
