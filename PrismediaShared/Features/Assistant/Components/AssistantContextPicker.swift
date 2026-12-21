import SwiftUI

/// Keep the search and the selection in the session so both survive a change of display.
struct AssistantContextPicker: View {
    @Bindable var session: AssistantSession
    let service: any AssistantServicing
    let showsNsfw: Bool
    #if os(iOS)
        @Environment(\.horizontalSizeClass) private var sizeClass
    #endif
    @State private var results: [EntityThumbnail] = []
    @State private var cursor: String?
    @State private var loading = false
    @State private var failed = false
    @State private var revision = UUID()

    private var twoPanes: Bool {
        #if os(iOS)
            sizeClass == .regular
        #else
            true
        #endif
    }

    private var term: String { session.searchTerm.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var selected: [AssistantContext] { session.pendingContext }
    private var full: Bool { selected.count == AssistantSession.contextLimit }

    var body: some View {
        NavigationStack {
            Group {
                if twoPanes {
                    PrismediaArrangedPanes {
                        library
                    } secondary: {
                        List { selection }
                            .overlay {
                                if selected.isEmpty {
                                    ContentUnavailableView("No items selected", systemImage: "plus.circle",
                                                           description: Text("Select items to include with your next message."))
                                }
                            }
                    }
                } else {
                    library
                }
            }
            .navigationTitle("Add context")
            #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    PrismediaToolbarActionButton("Done", systemImage: "checkmark") {
                        session.pickerPresented = false
                        session.searchTerm = ""
                    }
                }
            }
            .prismediaScreenBackground()
        }
        .task(id: term) { await search() }
    }

    private var library: some View {
        List {
            if !twoPanes { selection }
            if term.isEmpty {
                Text("Search for media, people, studios or collections.").foregroundStyle(PrismediaColor.textSecondary)
            } else {
                ForEach(results) { item in
                    let included = selected.contains { $0.entityID == item.id }
                    Button {
                        if included { session.removeContext(item.id) } else { session.addContext(item) }
                    } label: {
                        FullWidthButtonLabel {
                            HStack(spacing: PrismediaSpacing.medium) {
                                EntityThumbnailArtworkView(item: item, layout: .compact, preferredWidth: 42, showsProgress: false) { _ in }
                                    .allowsHitTesting(false)
                                VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
                                    Text(verbatim: item.title).font(.body.weight(.medium))
                                    Text([item.kind.displayLabel, item.subtitle].compactMap { $0 }.joined(separator: " · "))
                                        .font(PrismediaTypography.caption).foregroundStyle(PrismediaColor.textSecondary)
                                }
                                Spacer()
                                Image(systemName: included ? "checkmark.circle.fill" : "plus.circle")
                                    .foregroundStyle(included ? PrismediaColor.textPrimary : PrismediaColor.textSecondary)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .disabled(full && !included)
                    .accessibilityAddTraits(included ? .isSelected : [])
                }
                if loading {
                    ProgressView("Searching…")
                } else if failed {
                    Button("Retry search", systemImage: "arrow.clockwise") { Task { await search(more: cursor != nil) } }
                } else if results.isEmpty && cursor == nil {
                    ContentUnavailableView.search(text: term)
                } else if cursor != nil {
                    Button("Show more") { Task { await search(more: true) } }
                }
            }
        }
        #if os(iOS)
        .searchable(text: $session.searchTerm, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search your library")
        #else
        .searchable(text: $session.searchTerm, prompt: "Search your library")
        #endif
    }

    @ViewBuilder private var selection: some View {
        if !selected.isEmpty {
            Section {
                ForEach(selected, id: \.entityID) { item in
                    Button {
                        session.removeContext(item.entityID)
                    } label: {
                        FullWidthButtonLabel {
                            HStack {
                                Label(item.title ?? String(localized: "Current item"),
                                      systemImage: item.kind?.thumbnailFallbackSystemImage ?? "scope")
                                Spacer()
                                Image(systemName: "xmark.circle").foregroundStyle(PrismediaColor.textSecondary)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Remove from context")
                }
            } header: {
                Text("Selected · \(selected.count) of \(AssistantSession.contextLimit)")
            }
        }
    }

    private func search(more: Bool = false) async {
        let ticket = UUID()
        let query = term
        revision = ticket
        if !more { results = []; cursor = nil }
        failed = false
        loading = !query.isEmpty
        guard loading else { return }
        defer { if revision == ticket { loading = false } }
        do {
            if !more { try await Task.sleep(for: .milliseconds(220)) }
            let page = try await service.searchContext(query, cursor: cursor)
            guard !Task.isCancelled, revision == ticket, term == query else { return }
            var seen = Set(results.map(\.id))
            results += page.items.filter { (showsNsfw || !$0.isNsfw) && seen.insert($0.id).inserted }
            cursor = page.nextCursor == cursor ? nil : page.nextCursor
        } catch {
            if !Task.isCancelled, revision == ticket { failed = true }
        }
    }
}

#if DEBUG
    #Preview("Add context") {
        AssistantContextPicker(session: AssistantPreviewFixtures.session(), service: AssistantPreviewFixtures.Service(), showsNsfw: false)
            .preferredColorScheme(.dark)
    }
#endif
