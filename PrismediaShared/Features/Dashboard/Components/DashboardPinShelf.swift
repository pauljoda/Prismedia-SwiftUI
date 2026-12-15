import SwiftUI

/// Resolve a private search when the shelf is visible. A search with no matches can still be managed.
struct DashboardPinShelf: View {
    let pin: SearchPin
    let service: SearchPinService
    let allowsNsfwContent: Bool
    let revision: Int?
    let onOpen: (String, SearchHubFilterState) -> Void
    let onChange: (SearchPin?) -> Void

    @State private var items: [EntityThumbnail]?
    @State private var failed = false
    @State private var retry = 0
    @State private var renaming = false
    @State private var confirmingRemoval = false
    @State private var opening = false
    @State private var removing = false
    @State private var errorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: PrismediaSpacing.small) {
            HStack {
                DashboardSectionHeader(
                    title: pin.name, systemImage: "pin.fill",
                    colorRole: pin.criteria.kinds.count == 1 ? .entity(pin.criteria.kinds[0]) : .recent,
                    onSelect: { opening = true }
                )
                if opening || removing {
                    ProgressView()
                } else {
                    Menu {
                        Button("Rename", systemImage: "pencil") { renaming = true }
                        Button("Unpin", systemImage: "pin.slash", role: .destructive) {
                            confirmingRemoval = true
                        }
                    } label: {
                        Label("Manage \(pin.name)", systemImage: "ellipsis.circle")
                            .labelStyle(.iconOnly)
                            .frame(minWidth: PrismediaLayout.minimumHitTarget, minHeight: PrismediaLayout.minimumHitTarget)
                            .contentShape(Rectangle())
                    }
                    .confirmationDialog("Unpin “\(pin.name)”?", isPresented: $confirmingRemoval, titleVisibility: .visible) {
                        Button("Unpin", role: .destructive) {
                            Task { await remove() }
                        }
                    } message: {
                        Text("This removes the shelf from your Home screen on all devices. Your library stays unchanged.")
                    }
                }
            }
            .disabled(opening || removing)
            .padding(.horizontal, PrismediaSpacing.large)

            if failed {
                Button("Retry Shelf", systemImage: "arrow.clockwise") { retry &+= 1 }
                    .padding(.horizontal, PrismediaSpacing.large)
            } else if let items {
                let visibleItems = allowsNsfwContent ? items : items.filter { !$0.isNsfw }
                if visibleItems.isEmpty {
                    Text("No matches right now")
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, PrismediaSpacing.large)
                } else {
                    DashboardShelfRail(items: visibleItems)
                }
            } else {
                ProgressView("Loading shelf…")
                    .padding(.horizontal, PrismediaSpacing.large)
            }
        }
        .sheet(isPresented: $renaming) {
            SearchPinNameSheet(title: "Rename Shelf", initialName: pin.name) { name in
                onChange(try await service.rename(id: pin.id, name: name))
            }
        }
        .alert("Pinned Search", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
        .task(id: revision.map { $0 &+ retry }) {
            guard revision != nil else { return }
            failed = false
            do {
                let preview = try await service.preview(pin)
                guard !Task.isCancelled else { return }
                items = preview
            } catch {
                guard !Task.isCancelled else { return }
                failed = true
            }
        }
        .task(id: opening && revision != nil) {
            guard opening, revision != nil else { return }
            defer { opening = false }
            do {
                let search = try await service.resolve(pin)
                guard !Task.isCancelled else { return }
                onOpen(search.query, search.filters)
            } catch {
                guard !Task.isCancelled else { return }
                errorMessage = error.localizedDescription
            }
        }
    }

    private func remove() async {
        removing = true
        defer { removing = false }
        do {
            try await service.remove(id: pin.id)
            onChange(nil)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

#if DEBUG
    #Preview("Pinned Search") {
        let client = PrismediaAPIClient(
            serverURL: URL(string: "https://example.test")!,
            loader: makePreviewHTTPDataLoader(items: PrismediaPreviewData.allEntities)
        )
        PreviewShell(signedIn: true) {
            if let criteria = try? SearchPinCriteria(query: "", filters: SearchHubPreset.unreadBooks.filters) {
                DashboardPinShelf(
                    pin: SearchPin(id: UUID(), name: "Weekend Reads", criteria: criteria),
                    service: SearchPinService(client: client),
                    allowsNsfwContent: false, revision: 0, onOpen: { _, _ in }, onChange: { _ in }
                )
            }
        }
    }
#endif
