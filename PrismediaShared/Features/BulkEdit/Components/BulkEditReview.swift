#if os(iOS) || os(macOS)
    import SwiftUI

    struct BulkEditReview: View {
        let preview: BulkEditPreview
        let draft: BulkEditDraft
        let replacesUndo: Bool
        let onApply: () -> Void

        var body: some View {
            Section {
                if !draft.additions.isEmpty {
                    LabeledContent("Add Tags", value: draft.additions.map(\.title).joined(separator: ", "))
                }
                if !draft.removals.isEmpty {
                    LabeledContent("Remove Tags", value: draft.removals.map(\.title).joined(separator: ", "))
                }
                if draft.markOrganized {
                    Label("Mark as Organized", systemImage: "checkmark.circle")
                }
            } header: {
                Text("Changes")
            } footer: {
                if preview.plannedCount == 0 {
                    Text("No changes to apply.")
                } else if replacesUndo {
                    Text("Applying these changes replaces Undo for your previous edit.")
                } else {
                    Text("You can undo the latest batch during this session. Later edits are protected.")
                }
            }
            if preview.plannedCount > 0 {
                Section {
                    PrismediaButton(
                        preview.plannedCount == 1 ? "Apply to 1 Item" : "Apply to \(preview.plannedCount) Items",
                        systemImage: "checkmark", form: .fill, action: onApply
                    )
                    .accessibilityIdentifier("bulk.apply")
                }
                .listRowBackground(Color.clear)
            }
            Section {
                ForEach(preview.items) { item in
                    if item.skipped {
                        Label("Skipped", systemImage: "minus.circle").foregroundStyle(.secondary)
                    } else {
                        LabeledContent(item.title ?? "Untitled", value: item.willChange ? "Will change" : "Unchanged")
                    }
                }
            } header: {
                Text("Selected (\(preview.items.count))")
            } footer: {
                if preview.skippedCount > 0 {
                    Text("Skipped items are unavailable or don’t support this edit.")
                }
            }
        }
    }

    #if DEBUG
        #Preview("Review Changes") {
            let draft = BulkEditDraft(markOrganized: true)
            Form {
                BulkEditReview(
                    preview: BulkEditPreview(items: [
                        .init(entityID: UUID(), revision: "1", willChange: true, skipped: false, title: "The Coast"),
                        .init(entityID: UUID(), revision: nil, willChange: false, skipped: false, title: "Still Water"),
                    ], changes: draft.changes),
                    draft: draft, replacesUndo: false, onApply: {}
                )
            }
            .preferredColorScheme(.dark)
        }
    #endif
#endif
