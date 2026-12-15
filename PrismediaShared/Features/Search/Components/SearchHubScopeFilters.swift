import SwiftUI

/// Limit discovery to a library or to items linked to every selected person and tag.
struct SearchHubScopeFilters: View {
    @Binding var filters: SearchHubFilterState
    let service: SearchHubService

    @State private var libraries: [RequestLibraryRoot] = []
    @State private var libraryLoadFailed = false
    @State private var retry = 0

    var body: some View {
        Section {
            if !libraries.isEmpty || filters.libraryRoot != nil {
                Picker("Library", selection: libraryID) {
                    Text("All Libraries").tag(UUID?.none)
                    ForEach(libraries) { library in
                        Text(verbatim: library.label).tag(Optional(library.id))
                    }
                    if let id = filters.libraryRoot?.id, !libraries.contains(where: { $0.id == id }) {
                        Text("Unavailable").tag(Optional(id))
                    }
                }
                .accessibilityIdentifier("shell.search.library")
            }
            if libraryLoadFailed {
                Button("Retry Loading Libraries", systemImage: "arrow.clockwise") {
                    retry += 1
                }
            }
            relationLink(.person)
            relationLink(.tag)
        } header: {
            Text("Search Within")
        } footer: {
            if filters.relations.count > 1 {
                Text("Results must match every selected person and tag.")
            }
        }
        .task(id: retry) {
            libraryLoadFailed = false
            do {
                libraries = try await service.libraryRoots()
            } catch {
                if !Task.isCancelled { libraryLoadFailed = true }
            }
        }
    }

    private var libraryID: Binding<UUID?> {
        Binding(
            get: { filters.libraryRoot?.id },
            set: { id in filters.libraryRoot = libraries.first { $0.id == id } }
        )
    }

    private func relationLink(_ kind: EntityKind) -> some View {
        let items = filters.relations.filter { $0.kind == kind }
        return NavigationLink {
            SearchHubRelationPicker(selection: $filters.relations, kind: kind, service: service)
        } label: {
            LabeledContent(kind.groupLabel) {
                Text(items.isEmpty ? "Any" : items.map(\.title).joined(separator: ", "))
                    .lineLimit(1)
            }
        }
        .accessibilityIdentifier("shell.search.\(kind.rawValue)")
    }
}

#if DEBUG
    #Preview("Search Within") {
        @Previewable @State var filters = SearchHubFilterState()
        NavigationStack {
            Form {
                SearchHubScopeFilters(filters: $filters, service: SearchHubService(loader: SearchHubPreviewLoader()))
            }
        }
        .preferredColorScheme(.dark)
    }
#endif
