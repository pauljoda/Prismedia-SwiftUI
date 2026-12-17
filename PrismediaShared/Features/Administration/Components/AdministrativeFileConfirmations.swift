import SwiftUI

#if os(iOS) || os(macOS)
    struct AdministrativeFileConfirmations: ViewModifier {
        @Bindable var workspace: AdministrativeFileWorkspace

        func body(content: Content) -> some View {
            content
                .alert(
                    "Delete permanently?", isPresented: presented($workspace.deleteEntry), presenting: workspace.deleteEntry
                ) { entry in
                    Button("Delete Permanently", role: .destructive) {
                        guard workspace.isWritable(entry.rootID) else { return }
                        workspace.mutate { try await $0.delete(rootID: entry.rootID, path: entry.path) }
                    }
                    Button("Cancel", role: .cancel) {}
                } message: { entry in
                    Text(entry.isDirectory
                        ? "This deletes \(entry.name) and everything inside it from the server. It cannot be undone."
                        : "This deletes \(entry.name) from the server. It cannot be undone.")
                }
                .confirmationDialog(
                    "Change scan settings?", isPresented: presented($workspace.exclusionEntry), titleVisibility: .visible,
                    presenting: workspace.exclusionEntry
                ) { entry in
                    Button(entry.excluded ? "Remove Exclusion" : "Exclude") {
                        guard workspace.isWritable(entry.rootID) else { return }
                        workspace.mutate { try await $0.setExcluded(!entry.excluded, rootID: entry.rootID, path: entry.path) }
                    }
                    Button("Cancel", role: .cancel) {}
                } message: { entry in
                    Text("This changes how library scans treat \(entry.name). The file stays on the server.")
                }
                .confirmationDialog(
                    "Rescan this location?", isPresented: presented($workspace.rescanLocation), titleVisibility: .visible,
                    presenting: workspace.rescanLocation
                ) { location in
                    Button(location.path.isEmpty ? "Rescan Library" : "Rescan Folder",
                           role: location.path.isEmpty ? .destructive : nil) {
                        workspace.mutate { try await $0.rescan(rootID: location.rootID, path: location.path) }
                    }
                    Button("Cancel", role: .cancel) {}
                } message: { location in
                    Text(location.path.isEmpty
                        ? "A full rescan removes missing items from \(location.rootLabel). If the folder appears empty, the entire library could disappear from the catalog. Check the drive or network share first."
                        : "Scan \(location.displayPath) for changes.")
                }
                .alert("Files", isPresented: presented($workspace.message), presenting: workspace.message) { _ in
                    Button("OK", role: .cancel) {}
                } message: { Text($0) }
        }

        private func presented<T>(_ item: Binding<T?>) -> Binding<Bool> {
            Binding(get: { item.wrappedValue != nil }, set: { if !$0 { item.wrappedValue = nil } })
        }
    }
#endif
