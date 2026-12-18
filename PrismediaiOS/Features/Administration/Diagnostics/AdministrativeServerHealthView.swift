import SwiftUI

#if os(iOS)
    struct AdministrativeServerHealthView: View {
        @Environment(\.scenePhase) private var phase
        @State private var confirmation: AdministrativeMaintenanceAction?
        @State private var result: String?
        @State private var issue: String?
        let workspace: AdministrativeSettingsWorkspace
        let checks: any AdministrativeHealthChecking
        let service: any DiagnosticsServicing

        private var report: AdministrativeHealthReport { workspace.health }

        var body: some View {
            TimelineView(.periodic(from: .now, by: 10)) { context in
                Form {
                    AdministrativeHealthRows(report: report, date: context.date)
                    if let issue {
                        Label(issue, systemImage: "exclamationmark.triangle").foregroundStyle(PrismediaColor.warning)
                    }
                    if let result { Label(result, systemImage: "checkmark.circle") }
                    Section {
                        if workspace.busy { ProgressView("Queueing maintenance…") }
                        ForEach(AdministrativeMaintenanceAction.allCases, id: \.self) { action in
                            Button {
                                confirmation = action
                            } label: {
                                FullWidthButtonLabel { Label(action.title, systemImage: action.systemImage) }
                            }
                            .disabled(workspace.busy || report.api.loading || report.restore.loading)
                        }
                        Button {
                            workspace.opensJobs = true
                            workspace.page = nil
                        } label: {
                            FullWidthButtonLabel { Label("Open Jobs", systemImage: "arrow.up.right") }
                        }
                        .disabled(workspace.busy)
                    } header: {
                        Text("Maintenance")
                    } footer: {
                        Text("Maintenance runs on the server. Checks older than a minute are refreshed before queueing work.")
                    }
                }
                .prismediaSettingsForm()
                .prismediaScreenBackground()
            }
            .navigationTitle("Diagnostics")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    PrismediaToolbarActionButton("Refresh Diagnostics", systemImage: "arrow.clockwise") {
                        Task { await load() }
                    }
                    .disabled(report.api.loading || report.restore.loading || workspace.busy)
                }
            }
            .task(id: phase) { if phase == .active { await load() } }
            .refreshable { await load() }
            .confirmationDialog(
                confirmation?.confirmationTitle ?? "Queue maintenance?",
                isPresented: Binding(get: { confirmation != nil }, set: { if !$0 { confirmation = nil } }),
                titleVisibility: .visible, presenting: confirmation
            ) { action in
                Button("Queue Work") { Task { await perform(action) } }
                Button("Cancel", role: .cancel) {}
            } message: { action in
                if report.workerStatus(at: .now) == .ready {
                    Text(action.explanation)
                } else {
                    Text("\(action.explanation) If the worker is offline, queued jobs will wait until it reconnects.")
                }
            }
            .accessibilityIdentifier("administration.settings.diagnostics")
        }

        private func load() async {
            guard !workspace.busy else { return }
            issue = nil
            await report.refresh(using: checks)
        }

        private func perform(_ action: AdministrativeMaintenanceAction) async {
            guard !workspace.busy, !report.api.loading, !report.restore.loading else { return }
            workspace.busy = true
            issue = nil
            result = nil
            defer { workspace.busy = false }
            if !report.canQueue(at: .now) { await report.refreshPrerequisites(using: checks) }
            guard report.canQueue(at: .now) else {
                issue = "Maintenance needs a ready API and no pending or failed restore. Check the status above."
                return
            }
            do {
                let response: AdministrativeBulkJobResponse
                switch action {
                case .previews: response = try await service.rebuildPreviews()
                case .fingerprints: response = try await service.backfillFingerprints()
                }
                result = "\(response.enqueued) queued · \(response.skipped) skipped"
            } catch {
                issue = "Couldn’t confirm the request. Check Jobs before trying again."
            }
        }
    }
#endif
