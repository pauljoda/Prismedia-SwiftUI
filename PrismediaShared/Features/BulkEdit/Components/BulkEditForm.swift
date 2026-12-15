#if os(iOS) || os(macOS)
    import SwiftUI

    struct BulkEditForm: View {
        @Binding var draft: BulkEditDraft
        let items: [EntityThumbnail]
        let tags: SearchHubService
        let busy: Bool
        let errorMessage: String?
        let onPreview: () -> Void

        var body: some View {
            Section {
                tagLink(adding: true)
                tagLink(adding: false)
                Toggle("Mark as Organized", isOn: $draft.markOrganized)
            } header: {
                Text("Changes")
            } footer: {
                if draft.additions.count + draft.removals.count > BulkEditChanges.maxTags {
                    Text("Choose up to \(BulkEditChanges.maxTags) tags in total.")
                } else {
                    Text("Other tags and personal progress stay unchanged.")
                }
            }
            .disabled(busy)

            Section {
                PrismediaButton(
                    "Preview Changes", systemImage: "list.bullet.rectangle", form: .fill,
                    isLoading: busy, loadingTitle: "Checking…", action: onPreview
                )
                .disabled(!draft.changes.isValid)
                .accessibilityIdentifier("bulk.preview")
                if let errorMessage {
                    Text(errorMessage).foregroundStyle(PrismediaColor.destructive)
                }
            }
            .listRowBackground(Color.clear)

            Section("Selected (\(items.count))") {
                ForEach(items) { item in
                    Label(item.title, systemImage: item.kind.thumbnailFallbackSystemImage)
                }
            }
        }

        private func tagLink(adding: Bool) -> some View {
            let choice = Binding(
                get: { adding ? draft.additions : draft.removals },
                set: { draft.select($0, adding: adding) }
            )
            let title = adding ? "Add Tags" : "Remove Tags"
            return NavigationLink {
                SearchHubRelationPicker(selection: choice, kind: .tag, service: tags, title: title)
            } label: {
                LabeledContent(title, value: choice.wrappedValue.isEmpty ? "None" : choice.wrappedValue.map(\.title).joined(separator: ", "))
            }
        }
    }

    #if DEBUG
        #Preview("Bulk Changes") {
            @Previewable @State var draft = BulkEditDraft()
            NavigationStack {
                Form {
                    BulkEditForm(
                        draft: $draft, items: [PrismediaPreviewData.book],
                        tags: SearchHubService(loader: SearchHubPreviewLoader()),
                        busy: false, errorMessage: nil, onPreview: {}
                    )
                }
            }
            .preferredColorScheme(.dark)
        }
    #endif
#endif
