#if os(iOS) || os(macOS)
    import SwiftUI

    struct BulkEditOutcome: View {
        let batch: BulkEditBatch
        let working: Bool
        let onRetry: () -> Void
        let onUndo: () -> Void
        let onForget: () -> Void

        var body: some View {
            Section {
                if working {
                    ProgressView(batch.isUndo ? "Undoing changes…" : "Applying changes…")
                }
                LabeledContent(batch.isUndo ? "Restored" : "Changed", value: String(batch.isUndo ? batch.undoneCount : batch.changedCount))
                if batch.unchangedCount > 0 {
                    LabeledContent("Unchanged", value: String(batch.unchangedCount))
                }
                if batch.skippedCount > 0 {
                    LabeledContent("Skipped", value: String(batch.skippedCount))
                }
                if batch.pendingCount > 0 {
                    LabeledContent(working ? "Remaining" : "Unconfirmed", value: String(batch.pendingCount))
                }
            } header: {
                Text(batch.isUndo ? "Undo" : "Bulk Edit")
            } footer: {
                if batch.skippedCount > 0 {
                    Text("Items that changed or became unavailable were left alone.")
                }
            }
            if !working {
                if batch.canRetry {
                    Section {
                        if let error = batch.errorMessage {
                            Text(error).foregroundStyle(.secondary)
                        }
                        PrismediaButton("Retry Unconfirmed", systemImage: "arrow.clockwise", form: .fill, action: onRetry)
                        Button("Forget Edit", role: .destructive, action: onForget)
                    } footer: {
                        Text("Retry checks unconfirmed items without repeating confirmed changes.")
                    }
                } else if batch.canUndo {
                    Section {
                        PrismediaButton("Undo Changes", systemImage: "arrow.uturn.backward", form: .fill, action: onUndo)
                            .accessibilityIdentifier("bulk.undo")
                    } footer: {
                        Text("Undo skips items edited since this batch. It’s available for the latest edit during this session.")
                    }
                    .listRowBackground(Color.clear)
                }
            }
        }
    }

    #if DEBUG
        #Preview("Edit Summary") {
            let changes = BulkEditDraft(markOrganized: true).changes
            let preview = BulkEditPreview(items: [
                .init(entityID: UUID(), revision: "1", willChange: true, skipped: false, title: "The Coast")
            ], changes: changes)
            Form {
                BulkEditOutcome(
                    batch: BulkEditBatch(preview: preview, changes: changes),
                    working: true, onRetry: {}, onUndo: {}, onForget: {}
                )
            }
            .preferredColorScheme(.dark)
        }
    #endif
#endif
