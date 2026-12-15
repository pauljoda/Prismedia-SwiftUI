import SwiftUI

struct SearchHubLibraryResults: View {
    @Binding var expandedKinds: Set<EntityKind>

    let snapshot: SearchHubSnapshot
    let query: String
    let usesRegularLayout: Bool
    let topResultID: UUID?
    let showsProgress: Bool
    let onRetryPagination: () -> Void
    let onLoadNextPage: () -> Void

    var selection: Binding<EntityGridSelectionState>? = nil
    var selectableItems: [EntityThumbnail] = []

    var body: some View {
        VStack(alignment: .leading, spacing: PrismediaSpacing.extraExtraLarge) {
            if showsProgress {
                ProgressView()
                    .controlSize(.small)
                    .accessibilityLabel("Updating results")
            }

            if let selection {
                Text("^[\(selectableItems.count) editable item](inflect: true) loaded")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                EntityThumbnailGrid(items: selectableItems, minimumColumnWidth: 150) { item, layout in
                    EntityGridSelectionSurface(
                        item: item,
                        isSelectionActive: true,
                        isSelected: selection.wrappedValue.selectedIDs.contains(item.id),
                        onToggle: { selection.wrappedValue.toggle(item.id) }
                    ) {
                        EntityThumbnailCardView(item: item, layout: layout)
                            .accessibilityHidden(true)
                    }
                }
                .onChange(of: selectableItems.map(\.id)) { _, ids in
                    selection.wrappedValue.reconcile(withAvailableIDs: Set(ids))
                }
            } else if query.isEmpty {
                EntityThumbnailGrid(items: snapshot.searchResults, minimumColumnWidth: 150) { item, layout in
                    EntityThumbnailNavigationSurface(item: item, layout: layout)
                        .accessibilityIdentifier("shell.search.result.\(item.id.uuidString)")
                }
            } else {
                ForEach(sections) { section in
                    SearchHubResultGroup(
                        section: section,
                        isExpanded: expandedKinds.contains(section.kind),
                        usesRegularLayout: usesRegularLayout,
                        topResultID: topResultID
                    ) {
                        toggleExpansion(for: section.kind)
                    }
                }
            }

            paginationFooter
        }
    }

    private var sections: [SearchHubResultSection] {
        SearchHubCatalog.groupedResults(snapshot.searchResults, query: query)
    }

    @ViewBuilder
    private var paginationFooter: some View {
        if snapshot.isLoadingNextSearchPage {
            ProgressView("Loading more results…")
                .frame(maxWidth: .infinity)
                .padding(.vertical, PrismediaSpacing.large)
        } else if let message = snapshot.searchPaginationErrorMessage {
            VStack(spacing: PrismediaSpacing.medium) {
                Text(message)
                    .font(.callout)
                    .foregroundStyle(.secondary)

                PrismediaButton("Try Again", action: onRetryPagination)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, PrismediaSpacing.medium)
        } else if snapshot.hasMoreSearchResults {
            ProgressView()
                .frame(maxWidth: .infinity)
                .padding(.vertical, PrismediaSpacing.large)
                .onAppear(perform: onLoadNextPage)
                .accessibilityLabel("Loading more results")
        }
    }

    private func toggleExpansion(for kind: EntityKind) {
        if expandedKinds.contains(kind) {
            expandedKinds.remove(kind)
        } else {
            expandedKinds.insert(kind)
        }
    }
}

#if DEBUG
    #Preview("Search Library Results · Content") {
        @Previewable @State var expandedKinds = Set<EntityKind>()
        let query = "movie"

        ScrollView {
            SearchHubLibraryResults(
                expandedKinds: $expandedKinds,
                snapshot: SearchHubPreviewSnapshotFactory.content(query: query),
                query: query,
                usesRegularLayout: true,
                topResultID: PrismediaPreviewData.allEntities.first?.id,
                showsProgress: false,
                onRetryPagination: {},
                onLoadNextPage: {}
            )
            .padding(PrismediaSpacing.extraLarge)
        }
        .background(PrismediaBackdrop())
    }

    #Preview("Search Library Results · Selecting") {
        @Previewable @State var selection = EntityGridSelectionState(isActive: true)
        let snapshot = SearchHubPreviewSnapshotFactory.content(query: "movie")
        ScrollView {
            SearchHubLibraryResults(
                expandedKinds: .constant([]),
                snapshot: snapshot,
                query: "movie",
                usesRegularLayout: false,
                topResultID: nil,
                showsProgress: false,
                onRetryPagination: {},
                onLoadNextPage: {},
                selection: $selection,
                selectableItems: snapshot.searchResults
            )
            .padding(PrismediaSpacing.extraLarge)
        }
        .background(PrismediaBackdrop())
    }

    #Preview("Search Library Results · Updating") {
        @Previewable @State var expandedKinds = Set<EntityKind>()
        let query = "movie"

        SearchHubLibraryResults(
            expandedKinds: $expandedKinds,
            snapshot: SearchHubPreviewSnapshotFactory.loading(query: query),
            query: query,
            usesRegularLayout: false,
            topResultID: nil,
            showsProgress: true,
            onRetryPagination: {},
            onLoadNextPage: {}
        )
        .padding(PrismediaSpacing.extraLarge)
        .background(PrismediaBackdrop())
    }
#endif
