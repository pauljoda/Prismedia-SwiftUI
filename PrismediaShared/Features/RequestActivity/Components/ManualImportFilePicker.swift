import SwiftUI

#if os(iOS) || os(macOS)
    struct ManualImportFilePicker: View {
        @Environment(\.dismiss) private var dismiss
        @State private var search = ""
        let target: ManualImportTarget
        let files: [ManualImportFile]
        let used: Set<String>
        @Binding var choice: String

        var body: some View {
            let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
            let filtered = files.filter {
                $0.isSelectable && (query.isEmpty || $0.sourceRelativePath.localizedStandardContains(query))
            }
            List {
                Section {
                    Text(target.label).font(.headline).fixedSize(horizontal: false, vertical: true)
                    PrismediaFilterField(label: "Filter files", prompt: "Filter by name or path", text: $search)
                }
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                Section {
                    option("") { Text("No file selected") }
                    ForEach(filtered) { file in
                        option(file.sourceRelativePath) {
                            ManualImportFileLabel(file: file, mapped: used.contains(file.id))
                        }
                    }
                    if filtered.isEmpty {
                        Text(query.isEmpty ? "No files available for mapping." : "No matching files.")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .prismediaScreenBackground()
            .navigationTitle("Choose File")
            #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
            #endif
        }

        private func option(_ path: String, @ViewBuilder label: () -> some View) -> some View {
            Button {
                choice = path
                dismiss()
            } label: {
                HStack {
                    label().frame(maxWidth: .infinity, alignment: .leading)
                    if choice == path {
                        Image(systemName: "checkmark").accessibilityHidden(true)
                    }
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(choice == path ? .isSelected : [])
        }
    }
#endif
