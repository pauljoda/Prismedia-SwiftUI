#if os(iOS) || os(macOS)
    import SwiftUI

    struct BulkEditSheet: View {
        @Environment(\.dismiss) private var dismiss
        let editor: BulkEditSession
        let items: [EntityThumbnail]
        let service: BulkEditService
        let tags: SearchHubService
        let onMutation: () -> Void

        @State private var draft = BulkEditDraft()
        @State private var preview: BulkEditPreview?
        @State private var showingResult = false
        @State private var previewError: String?
        @State private var work: Task<Void, Never>?
        @State private var confirmingForget = false

        private var busy: Bool { work != nil }
        private var reviewingHistory: Bool { items.isEmpty || showingResult }

        var body: some View {
            NavigationStack {
                Form {
                    if reviewingHistory, let batch = editor.last {
                        BulkEditOutcome(
                            batch: batch, working: busy,
                            onRetry: { run(batch) },
                            onUndo: {
                                var undo = batch
                                undo.startUndo()
                                run(undo)
                            },
                            onForget: { confirmingForget = true }
                        )
                    } else if let preview {
                        BulkEditReview(
                            preview: preview, draft: draft, replacesUndo: editor.hasHistory,
                            onApply: { run(BulkEditBatch(preview: preview, changes: draft.changes)) }
                        )
                    } else {
                        BulkEditForm(
                            draft: $draft, items: items, tags: tags,
                            busy: busy, errorMessage: previewError, onPreview: check
                        )
                    }
                }
                .formStyle(.grouped)
                .prismediaScreenBackground()
                .navigationTitle(reviewingHistory ? "Edit Summary" : preview == nil ? "Edit Selected" : "Review Changes")
                .prismediaInlineNavigationTitle()
                .toolbar {
                    if busy {
                        ToolbarItem(placement: .cancellationAction) {
                            PrismediaToolbarActionButton("Stop", systemImage: "stop.fill") { work?.cancel() }
                        }
                    } else if reviewingHistory {
                        ToolbarItem(placement: .confirmationAction) {
                            PrismediaToolbarActionButton("Done", systemImage: "checkmark") { dismiss() }
                        }
                    } else if preview != nil {
                        ToolbarItem(placement: .cancellationAction) {
                            PrismediaToolbarActionButton("Edit Changes", systemImage: "chevron.backward") { preview = nil }
                        }
                    } else {
                        ToolbarItem(placement: .cancellationAction) {
                            PrismediaToolbarActionButton("Cancel", systemImage: "xmark") { dismiss() }
                        }
                    }
                }
            }
            .interactiveDismissDisabled(busy)
            .onDisappear { work?.cancel() }
            .confirmationDialog("Forget this edit?", isPresented: $confirmingForget, titleVisibility: .visible) {
                Button("Forget Edit", role: .destructive) {
                    editor.last = nil
                    dismiss()
                }
            } message: {
                Text("Already saved changes will stay in your library. You will lose retry and undo for this batch.")
            }
            #if os(macOS)
                .frame(minWidth: 410, idealWidth: 500, minHeight: 450, idealHeight: 600)
            #endif
        }

        private func check() {
            guard !busy, draft.changes.isValid else { return }
            previewError = nil
            let changes = draft.changes
            work = Task {
                defer { work = nil }
                do {
                    let result = try await service.preview(ids: items.map(\.id), changes: changes)
                    guard !Task.isCancelled, draft.changes == changes else { return }
                    preview = result
                } catch {
                    if !Task.isCancelled { previewError = error.localizedDescription }
                }
            }
        }

        private func run(_ batch: BulkEditBatch) {
            guard !busy, batch.canRetry else { return }
            editor.last = batch
            showingResult = true
            work = Task {
                defer { work = nil }
                editor.last = await service.run(batch) { editor.last = $0 }
                onMutation()
            }
        }
    }

    #if DEBUG
        #Preview("Edit Selected") {
            let client = PrismediaAPIClient(
                serverURL: URL(string: "https://example.test")!,
                loader: makePreviewHTTPDataLoader(items: PrismediaPreviewData.allEntities)
            )
            PreviewShell(signedIn: true) {
                BulkEditSheet(
                    editor: BulkEditSession(), items: [PrismediaPreviewData.book, PrismediaPreviewData.series],
                    service: BulkEditService(client: client),
                    tags: SearchHubService(loader: SearchHubPreviewLoader()), onMutation: {}
                )
            }
        }
    #endif
#endif
