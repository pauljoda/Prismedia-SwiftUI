#if os(iOS)
    import SwiftUI

    /// Finds a tag that photos already have, or names a new one.
    struct PhotoTagPicker: View {
        @Environment(\.dismiss) private var dismiss
        @State private var tags: [PhotoTag]?
        @State private var query = ""
        let service: any PhotoEditing
        /// Names of tags that are not offered.
        let excluded: Set<String>
        let add: (String) -> Void

        var body: some View {
            List {
                if let name = newName {
                    row {
                        Label("Add “\(name)”", systemImage: "plus")
                    } action: {
                        choose(name)
                    }
                    .accessibilityIdentifier("photos.tag-picker.new")
                }
                ForEach(matches) { tag in
                    row {
                        LabeledContent(tag.name) { Text(tag.count, format: .number).monospacedDigit() }
                    } action: {
                        choose(tag.name)
                    }
                }
            }
            .overlay {
                if tags == nil {
                    ProgressView()
                } else if matches.isEmpty, newName == nil {
                    ContentUnavailableView("No Tags", systemImage: "tag")
                }
            }
            .navigationTitle("Add Tag")
            .prismediaInlineNavigationTitle()
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Name")
            .onSubmit(of: .search) { if let name = newName ?? matches.first?.name { choose(name) } }
            // Without this list, names can still be typed.
            .task { tags = (try? await service.tags(PhotoFilters()).tags) ?? [] }
        }

        private var text: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

        private var matches: [PhotoTag] {
            (tags ?? []).filter {
                !excluded.contains($0.name) && (text.isEmpty || $0.name.localizedStandardContains(text))
            }
        }

        private var newName: String? {
            let isKnown = ((tags ?? []).map(\.name) + excluded).contains {
                $0.caseInsensitiveCompare(text) == .orderedSame
            }
            return text.isEmpty || isKnown ? nil : text
        }

        private func row(@ViewBuilder label: () -> some View, action: @escaping () -> Void) -> some View {
            Button(action: action) {
                label().frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect)
            }
            .foregroundStyle(PrismediaColor.textPrimary)
        }

        private func choose(_ name: String) {
            add(name)
            dismiss()
        }
    }

    #if DEBUG
        #Preview("Photo Tag Picker") {
            PhotosPreview { PhotoTagPicker(service: $0.service, excluded: ["hiking"]) { _ in } }
        }
    #endif
#endif
