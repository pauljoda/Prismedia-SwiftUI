import SwiftUI

#if os(iOS)
    /// Native administrative activity. The host retains choices and inspections through a shell change.
    struct AdministrativeActivityView: View {
        @Environment(AdministrativeJobWorkspace.self) private var workspace
        @Environment(\.scenePhase) private var phase
        @Environment(\.prismediaPageIsActive) private var active
        let service: any AdministrativeJobServicing
        let client: any AdministrativeJobGraphServicing

        var body: some View {
            NavigationStack {
                List {
                    if let session = workspace.session {
                        AdministrativeJobFeedbackView(session: session)
                        if session.hasLoaded {
                            AdministrativeActivityControls(workspace: workspace, snapshot: session.snapshot)
                            switch workspace.section {
                            case .activity: activity(session.snapshot)
                            case .alerts: notifications
                            case .workflows: workflows
                            case .tools:
                                AdministrativeJobCatalogSections(
                                    snapshot: session.snapshot, isWorking: session.isMutating || session.refreshError != nil,
                                    onRun: { workspace.pending = $0 }, onConfirm: { workspace.pending = $0 })
                            }
                        }
                    }
                }
                .overlay {
                    if workspace.session?.hasLoaded != true && workspace.session?.refreshError == nil {
                        PrismediaLoadingView("Loading jobs…")
                    }
                }
                .prismediaScreenBackground()
                .navigationTitle("Jobs")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        PrismediaToolbarActionButton("Job Notifications", systemImage: workspace.alerts.unread.isEmpty ? "bell" : "bell.badge") {
                            workspace.section = .alerts
                            workspace.alerts.markRead()
                        }
                    }
                    ToolbarItem(placement: .primaryAction) {
                        Menu("Job Actions", systemImage: "ellipsis") {
                            Button("Refresh", systemImage: "arrow.clockwise") { Task { await refresh() } }
                            Button("Open Web Manager", systemImage: "safari") { workspace.showsWeb = true }
                            if let session = workspace.session, session.refreshError == nil {
                                if session.snapshot.failedCount > 0 {
                                    Button("Clear All Failures", systemImage: "xmark.circle", role: .destructive) {
                                        workspace.pending = .clearFailures(type: nil)
                                    }
                                }
                                if session.snapshot.activeCount + session.snapshot.queuedCount > 0 {
                                    Button("Stop All Jobs", systemImage: "stop.fill", role: .destructive) {
                                        workspace.pending = .stop(type: nil)
                                    }
                                }
                            }
                        }
                        .prismediaToolbarActionLabelStyle()
                        .disabled(workspace.session?.isMutating == true)
                    }
                }
                .confirmationDialog(
                    workspace.pending?.confirmationTitle ?? "Confirm", isPresented: Binding(
                        get: { workspace.pending != nil }, set: { if !$0 { workspace.pending = nil } }),
                    titleVisibility: .visible, presenting: workspace.pending
                ) { command in
                    Button(command.actionTitle, role: command.isDestructive ? .destructive : nil) {
                        Task { await workspace.session?.perform(command) }
                    }
                    Button("Cancel", role: .cancel) {}
                } message: { command in Text(command.confirmationMessage) }
                .alert("Couldn’t Complete Action", isPresented: Binding(
                    get: { workspace.session?.actionError != nil },
                    set: { if !$0 { workspace.session?.actionError = nil } })
                ) { Button("OK", role: .cancel) {} } message: { Text(workspace.session?.actionError ?? "") }
                .refreshable { await refresh() }
            }
            .accessibilityIdentifier("administration.jobs")
            .task(id: observationKey) {
                guard phase == .active, active, !workspace.showsWeb else { return }
                await workspace.monitor(service: service, client: client)
            }
        }

        private var observationKey: String {
            "\(ObjectIdentifier(workspace))-\(phase)-\(active)-\(workspace.showsWeb)-\(workspace.section == .workflows)"
        }

        private func refresh() async {
            guard let session = workspace.session else { return }
            await session.refresh()
            if workspace.section == .workflows { await workspace.refreshGraphs(client) }
        }

        @ViewBuilder private func activity(_ snapshot: AdministrativeJobListResponse) -> some View {
            if !workspace.alerts.unread.isEmpty {
                Button {
                    workspace.section = .alerts
                } label: {
                    Label("View new alerts (\(workspace.alerts.unread.count))", systemImage: "bell.badge")
                        .frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect)
                }
            }
            let filtered = snapshot.items.filter { workspace.filter.matches($0) && $0.matches(workspace.query) }
            if filtered.isEmpty {
                ContentUnavailableView("No Matching Jobs", systemImage: "waveform.path.ecg",
                                       description: Text("Change your filters or start a job in Tools."))
            } else {
                Section("Recent jobs · \(filtered.count)") {
                    ForEach(filtered) { job in jobRow(job) }
                }
            }
        }

        @ViewBuilder private var notifications: some View {
            Section {
                if workspace.alerts.items.isEmpty {
                    Label("No new alerts", systemImage: "bell").foregroundStyle(.secondary)
                } else {
                    ForEach(workspace.alerts.items) { job in jobRow(job) }
                    Button { workspace.alerts.clear() } label: {
                        Label("Clear Alerts", systemImage: "bell.slash")
                            .frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect)
                    }
                }
            } header: {
                Text("Job notifications")
            } footer: {
                Text("Up to 50 failures and key completions observed while Jobs is open in this session. No push notifications.")
            }
        }

        private func jobRow(_ job: AdministrativeJobRun) -> some View {
            Button { workspace.selected = job } label: {
                AdministrativeJobSummaryRow(job: job)
            }.buttonStyle(.plain)
        }

        @ViewBuilder private var workflows: some View {
            let query = workspace.workflowQuery.trimmingCharacters(in: .whitespacesAndNewlines)
            let visible = workspace.graphs.filter {
                query.isEmpty || $0.displayName.localizedStandardContains(query)
                    || $0.waitReason?.localizedStandardContains(query) == true
                    || $0.currentNodeType?.localizedStandardContains(query) == true
            }
            if let error = workspace.graphError {
                PrismediaRetryView(title: "Couldn’t Load Workflows", message: error) {
                    Task { await workspace.refreshGraphs(client) }
                }
            } else if visible.isEmpty {
                ContentUnavailableView("No Workflows", systemImage: "point.3.connected.trianglepath.dotted")
            }
            ForEach(visible) { graph in
                Button { workspace.workflow = graph } label: {
                    VStack(alignment: .leading, spacing: PrismediaSpacing.small) {
                        Text(graph.displayName).font(.headline)
                        Text("\(graph.status.replacingOccurrences(of: "-", with: " ").capitalized) · \(graph.terminalNodeCount) of \(graph.nodeCount) steps")
                            .font(.subheadline).foregroundStyle(.secondary)
                        if let reason = graph.waitReason { Text(reason).foregroundStyle(PrismediaColor.warning) }
                        if graph.warningCount > 0 {
                            Label("\(graph.warningCount) warnings", systemImage: "exclamationmark.triangle")
                                .foregroundStyle(PrismediaColor.warning)
                        }
                        if graph.isActive {
                            ProgressView(value: Double(graph.progress), total: 100).accessibilityLabel("Workflow progress")
                        }
                    }
                    .padding(.vertical, PrismediaSpacing.small)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
    }
#endif
