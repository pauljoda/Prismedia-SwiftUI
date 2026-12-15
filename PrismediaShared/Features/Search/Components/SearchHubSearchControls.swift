import SwiftUI

struct SearchHubSearchControls: View {
    @Binding var filters: SearchHubFilterState

    let usesRegularLayout: Bool

    var body: some View {
        if filters.isDefault {
            SearchHubKindSelector(filters: $filters, usesRegularLayout: usesRegularLayout)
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
