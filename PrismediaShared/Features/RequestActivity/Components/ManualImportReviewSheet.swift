import SwiftUI

#if os(iOS) || os(macOS)
    /// A held download stays untouched until the administrator accepts an explicit plan or rejects the release.
    struct ManualImportReviewSheet: View {
        @Environment(\.dismiss) private var dismiss
        @Environment(PrismediaAppEnvironment.self) private var environment
        @State private var review: ManualImportReview?
        @State private var choices: [UUID: String] = [:]
        @State private var loading = false
        @State private var saving = false
        @State private var errorMessage: String?
        @State private var confirmsImport = false
        @State private var confirmsReject = false
        #if os(iOS)
            @State private var showsWebManager = false
        #endif

        let summary: RequestActivityAcquisitionSummary
        let service: any ManualImportServicing
        let session: AuthSession
        let onAccepted: (RequestActivityAcquisitionDetail) -> Void
        let onRejected: () -> Void

        private var authorized: Bool { environment.session == session && session.user.isAdmin }

        var body: some View {
            NavigationStack {
                List {
                    Section {
                        Text(summary.title).font(.title2.bold()).fixedSize(horizontal: false, vertical: true)
                        if let message = review?.message, message != review?.warning, message != summary.statusMessage {
                            Text(message).font(.subheadline).foregroundStyle(.secondary)
                        }
                        if let warning = review?.confirmationWarning ?? summary.statusMessage {
                            Label(warning, systemImage: "exclamationmark.shield")
                                .font(.subheadline).foregroundStyle(PrismediaColor.warning)
                        }
                    }
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    if loading { PrismediaLoadingView("Checking downloaded files…") }
                    if let errorMessage {
                        PrismediaRetryView(
                            title: "Review Needs Attention", message: errorMessage,
                            isRetrying: loading, retry: { Task { await load() } })
                    }
                    if let review {
                        let plan = ManualImportPlan(review: review, choices: choices, kind: summary.kind)
                        if review.available {
                            ManualImportAssignments(review: review, plan: plan, choices: $choices)
                        }
                        Section {
                            DisclosureGroup("Downloaded Files (\(review.files.count))") {
                                ForEach(review.files) { file in
                                    ManualImportFileLabel(file: file, mapped: plan.used.contains(file.id))
                                        .textSelection(.enabled)
                                }
                            }
                        }
                        actions(review: review, plan: plan)
                    }
                    #if os(iOS)
                        if errorMessage != nil || review?.available == false {
                            PrismediaButton("Open Web Manager", systemImage: "safari", form: .fill) {
                                showsWebManager = true
                            }
                            .listRowBackground(Color.clear)
                        }
                    #endif
                }
                .disabled(loading || saving || !authorized)
                .prismediaScreenBackground()
                .navigationTitle("Review Files")
                #if os(iOS)
                    .navigationBarTitleDisplayMode(.inline)
                #endif
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        PrismediaToolbarActionButton("Close", systemImage: "xmark") { dismiss() }
                            .disabled(saving)
                    }
                    ToolbarItem(placement: .primaryAction) {
                        PrismediaToolbarActionButton("Refresh", systemImage: "arrow.clockwise") {
                            Task { await load() }
                        }
                        .disabled(saving || loading)
                    }
                }
                .task(id: summary.id) { if review == nil { await load() } }
                .onChange(of: authorized) { if !authorized { dismiss() } }
                #if os(iOS)
                    .sheet(isPresented: $showsWebManager, onDismiss: { dismiss() }) {
                        NavigationStack {
                            EmbeddedAdminContentView(
                                session: session,
                                path: "/downloads?acquisitionId=\(summary.id.uuidString.lowercased())&nativeContent")
                                .navigationTitle("Web Manager")
                                .navigationBarTitleDisplayMode(.inline)
                                .toolbar {
                                    ToolbarItem(placement: .confirmationAction) {
                                        PrismediaToolbarActionButton("Done", systemImage: "checkmark") { showsWebManager = false }
                                    }
                                }
                        }
                        .presentationSizing(.page)
                    }
                #endif
            }
            .interactiveDismissDisabled(saving)
            #if os(iOS)
                .presentationSizing(.page)
            #else
                .frame(minWidth: 440, minHeight: 480)
            #endif
        }

        private func actions(review: ManualImportReview, plan: ManualImportPlan) -> some View {
            Section {
                PrismediaGlassButtonStack(spacing: PrismediaSpacing.medium) {
                    if review.available {
                        PrismediaButton(
                            "Accept and Import", systemImage: "checkmark", variant: .prominent,
                            form: .fill, primaryTint: PrismediaColor.onMedia
                        ) {
                            if review.confirmationWarning != nil { confirmsImport = true }
                            else { Task { await submit() } }
                        }
                        .disabled(!plan.ready || errorMessage != nil)
                        .alert("Import these files?", isPresented: $confirmsImport) {
                            Button("Accept and Import", role: .destructive) { Task { await submit() } }
                            Button("Cancel", role: .cancel) {}
                        } message: {
                            Text("\(review.confirmationWarning ?? "") Only mapped files will be imported. Continue only after verifying the selected media.")
                        }
                    }
                    PrismediaButton(
                        "Reject and Search Again", systemImage: "nosign", variant: .destructive, form: .fill
                    ) { confirmsReject = true }
                    .disabled(errorMessage != nil)
                    .alert("Reject this release?", isPresented: $confirmsReject) {
                        Button("Reject", role: .destructive) { Task { await reject() } }
                        Button("Cancel", role: .cancel) {}
                    } message: {
                        Text("This deletes the download and its data, blocks this exact release and starts a new search for the requested item.")
                    }
                    if saving { ProgressView("Updating import…") }
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }
        }

        private func load() async {
            guard authorized, !loading, !saving else { return }
            loading = true
            defer { loading = false }
            do {
                let latest = try await service.manualImportReview(id: summary.id)
                guard !Task.isCancelled, authorized else { return }
                choices = latest.reconciled(choices)
                review = latest
                errorMessage = nil
            } catch {
                if !Task.isCancelled { errorMessage = error.localizedDescription }
            }
        }

        private func submit() async {
            guard authorized, let review, !saving, !loading, errorMessage == nil else { return }
            let plan = ManualImportPlan(review: review, choices: choices, kind: summary.kind)
            guard plan.ready else { return }
            saving = true
            defer { saving = false }
            do {
                let result = try await service.submitManualImport(id: summary.id, selections: plan.selections)
                guard authorized else { return }
                onAccepted(result)
                dismiss()
            } catch { errorMessage = error.localizedDescription }
        }

        private func reject() async {
            guard authorized, !saving, !loading, errorMessage == nil else { return }
            saving = true
            defer { saving = false }
            do {
                try await service.rejectManualImport(id: summary.id)
                guard authorized else { return }
                onRejected()
                dismiss()
            } catch { errorMessage = error.localizedDescription }
        }
    }
#endif
