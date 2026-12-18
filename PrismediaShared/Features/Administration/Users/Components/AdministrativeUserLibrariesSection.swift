import SwiftUI

/// Filters only the visible library list. Grants on hidden roots remain in the draft.
struct AdministrativeUserLibrariesSection: View {
    @Binding var draft: AdministrativeUserDraft
    let roots: [AdministrativeLibraryRoot]
    let hasGrantSnapshot: Bool
    @State private var query = ""

    var body: some View {
        let available = roots.filter { !$0.isNsfw || draft.allowNsfw }
        let selected = draft.rootIDs.intersection(available.map(\.id)).count
        let filter = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let visible = available.filter { filter.isEmpty || $0.label.localizedStandardContains(filter) }
        Section {
            if draft.role == .admin {
                Label("All libraries", systemImage: "checkmark.shield")
            } else if !hasGrantSnapshot {
                Label("Library access unavailable", systemImage: "lock")
            } else if available.isEmpty {
                Text("No libraries available.").foregroundStyle(.secondary)
            } else {
                #if os(iOS) || os(macOS)
                    if available.count > 5 || !query.isEmpty {
                        PrismediaFilterField(label: "Filter libraries", prompt: "Filter libraries", text: $query)
                            .listRowBackground(EmptyView())
                            .listRowInsets(EdgeInsets())
                    }
                #endif
                if visible.isEmpty { Text("No matching libraries.").foregroundStyle(.secondary) }
                ForEach(visible) { root in
                    Toggle(isOn: Binding(
                        get: { draft.rootIDs.contains(root.id) },
                        set: { selected in
                            if selected { draft.rootIDs.insert(root.id) }
                            else { draft.rootIDs.remove(root.id) }
                        }
                    )) {
                        VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
                            Text(root.label)
                            if root.isNsfw { Text("NSFW").font(.caption).foregroundStyle(.secondary) }
                            if !root.enabled { Text("Disabled").font(.caption).foregroundStyle(.secondary) }
                        }
                    }
                }
            }
        } header: {
            if draft.role != .admin && hasGrantSnapshot {
                Text("Library Access · \(selected) of \(available.count)")
            } else {
                Text("Library Access")
            }
        } footer: {
            if draft.role == .admin {
                Text("Administrators can manage every library. The NSFW permission still applies.")
            } else if !hasGrantSnapshot {
                Text("Reload users before changing library access. Other edits leave existing grants unchanged.")
            } else if draft.rootIDs.count > selected {
                Text("Some assigned libraries are hidden. Turning off NSFW access also removes restricted grants.")
            } else if selected == 0 {
                Text("This member has no assigned libraries.")
            }
        }
    }
}

#if DEBUG
    #Preview {
        @Previewable @State var draft = AdministrativeUserDraft(user: nil)
        Form { AdministrativeUserLibrariesSection(draft: $draft, roots: [], hasGrantSnapshot: true) }
    }
#endif
