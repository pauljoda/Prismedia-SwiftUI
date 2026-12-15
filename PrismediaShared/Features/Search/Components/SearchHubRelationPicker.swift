import SwiftUI

/// Read-only lookup. Keep selected items visible when refining the search or changing pages.
struct SearchHubRelationPicker: View {
    @Binding var selection: [EntityThumbnail]
    let kind: EntityKind
    let service: SearchHubService
    var title: String? = nil

    @State private var query = ""
    @State private var snapshot = SearchHubSnapshot()

    private var selected: [EntityThumbnail] {
        selection.filter { $0.kind == kind }
    }

    var body: some View {
        List {
            if !selected.isEmpty {
                Section("Selected") {
                    ForEach(selected) { item in
                        choice(item, selected: true)
                    }
                    if selected.count > 1 {
                        Button("Clear \(kind.groupLabel)", systemImage: "xmark.circle") {
                            selection.removeAll { $0.kind == kind }
                        }
                    }
                }
            }

            Section(kind.groupLabel) {
                switch snapshot.searchState {
                case .idle, .loading:
                    ProgressView("Searching…")
                case .empty:
                    if query.isEmpty {
                        ContentUnavailableView("No \(kind.groupLabel)", systemImage: kind.thumbnailFallbackSystemImage)
                    } else {
                        ContentUnavailableView.search(text: query)
                    }
                case .failed:
                    Button("Try Again", systemImage: "arrow.clockwise") {
                        Task { await search() }
                    }
                case .content:
                    ForEach(snapshot.searchResults) { item in
                        if !selection.contains(where: { $0.id == item.id }) {
                            choice(item, selected: false)
                        }
                    }
                    if snapshot.isLoadingNextSearchPage {
                        ProgressView("Loading more…")
                    } else if snapshot.hasMoreSearchResults {
                        Button(snapshot.searchPaginationErrorMessage == nil ? "Load More" : "Try Again") {
                            Task { await search(nextPage: true) }
                        }
                    }
                }
            }
        }
        .navigationTitle(title ?? kind.groupLabel)
        .prismediaScreenBackground()
        .searchable(text: $query, prompt: "Search \(kind.groupLabel.lowercased())")
        .task(id: query) { await search() }
    }

    private func choice(_ item: EntityThumbnail, selected: Bool) -> some View {
        Button {
            if selected {
                selection.removeAll { $0.id == item.id }
            } else {
                selection.append(item)
            }
        } label: {
            FullWidthButtonLabel {
                HStack {
                    if kind == .person {
                        EntityThumbnailCardView(item: item, layout: .compact, preferredWidth: 44)
                    }
                    Text(verbatim: item.title)
                    Spacer()
                    if selected {
                        Image(systemName: "checkmark")
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityHint(selected ? "Deselect this item" : "Select this item")
    }

    private func search(nextPage: Bool = false) async {
        let request = nextPage
            ? snapshot.beginNextSearchPage(currentQuery: query)
            : snapshot.beginSearch(query: query, filters: SearchHubFilterState(selectedKinds: [kind]))
        guard let request else { return }

        do {
            let page = try await service.search(
                request: request, debounce: query.isEmpty || nextPage ? .zero : .milliseconds(250)
            )
            if nextPage {
                snapshot.receiveNextSearchPage(page, for: request, currentQuery: query)
            } else {
                snapshot.receiveSearch(page, for: request, currentQuery: query)
            }
        } catch {
            guard !Task.isCancelled else { return }
            if nextPage {
                snapshot.failNextSearchPage(for: request, currentQuery: query)
            } else {
                snapshot.failSearch(for: request, currentQuery: query)
            }
        }
    }
}

#if DEBUG
    #Preview("Search People") {
        @Previewable @State var selection: [EntityThumbnail] = []
        NavigationStack {
            SearchHubRelationPicker(
                selection: $selection, kind: .person,
                service: SearchHubService(loader: SearchHubPreviewLoader())
            )
        }
        .preferredColorScheme(.dark)
    }
#endif
