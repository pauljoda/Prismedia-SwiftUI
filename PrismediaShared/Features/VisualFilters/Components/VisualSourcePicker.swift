import SwiftUI

/// Search stays scoped to the item whose settings will be saved.
struct VisualSourcePicker: View {
    @Environment(\.visualFilterService) private var service
    @Environment(\.dismiss) private var dismiss
    let parent: UUID
    @Binding var selected: VisualFilterSource?
    @State private var query = ""
    @State private var items = [VisualFilterSource]()
    @State private var total = 0
    @State private var failed = false
    @State private var loading = true
    @State private var offset = 0
    @State private var retry = 0

    var body: some View {
        NavigationStack {
            List {
                ForEach(items) { source in
                    Button {
                        selected = source
                        dismiss()
                    } label: {
                        HStack {
                            VStack(alignment: .leading) {
                                Text(source.label)
                                if source.hasOverride {
                                    Text("Has a more specific setting").font(.caption).foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            if source.id == selected?.id { Image(systemName: "checkmark") }
                        }
                    }
                }
                if failed {
                    Button("Try Again") { retry += 1 }
                } else if loading {
                    ProgressView()
                } else if items.isEmpty {
                    Text("No matching previews")
                } else if items.count < total {
                    Button("Load More") { offset = items.count }
                }
            }
            .navigationTitle("Preview Source")
            .searchable(text: $query)
            .onChange(of: query) { _, _ in
                offset = 0
                items = []
            }
            .task(id: "\(retry)/\(offset)/\(query)") {
                failed = false
                loading = true
                do {
                    if !query.isEmpty && offset == 0 { try await Task.sleep(for: .milliseconds(250)) }
                    guard let service else { throw URLError(.resourceUnavailable) }
                    let page = try await service.sources(for: parent, search: query, offset: offset)
                    try Task.checkCancellation()
                    items = offset == 0 ? page.items : items + page.items
                    total = page.total
                } catch {
                    if Task.isCancelled { return }
                    failed = true
                }
                loading = false
            }
            #if !os(tvOS)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        PrismediaToolbarActionButton("Cancel", systemImage: "xmark") { dismiss() }
                    }
                }
            #endif
        }
    }
}

#Preview {
    VisualSourcePicker(parent: UUID(), selected: .constant(nil))
}
