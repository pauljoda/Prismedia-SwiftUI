import SwiftUI

#if os(iOS)
    struct AdministrativeWorkflowInspector: View {
        @Environment(\.dismiss) private var dismiss
        @Environment(PrismediaAppRouter.self) private var router
        @Environment(\.scenePhase) private var phase
        @State private var detail: AdministrativeJobGraphDetail?
        @State private var issue: String?
        @State private var actionError: String?
        @State private var stopping = false
        @State private var confirmsStop = false
        let graph: AdministrativeJobGraph
        let client: any AdministrativeJobGraphServicing

        var body: some View {
            let current = detail?.graph ?? graph
            NavigationStack {
                List {
                    Section {
                        Text(current.displayName).font(.headline)
                        LabeledContent("Status", value: current.status.replacingOccurrences(of: "-", with: " ").capitalized)
                        ProgressView(value: Double(current.progress), total: 100) {
                            Text("\(current.terminalNodeCount) of \(current.nodeCount) steps finished")
                        }
                        if let reason = current.waitReason { Text(reason).foregroundStyle(PrismediaColor.warning) }
                        if let kind = current.rootEntityKind.map({ EntityKind(rawValue: $0) }), kind.definition != nil,
                           let id = current.rootEntityId.flatMap(UUID.init(uuidString:)) {
                            Button {
                                dismiss()
                                router.openLinkedEntity(EntityLink(entityID: id, kind: kind))
                            } label: {
                                Label("Open \(kind.displayLabel)", systemImage: "arrow.up.right")
                                    .frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect)
                            }
                        }
                    }
                    if let issue { Text(issue).foregroundStyle(PrismediaColor.warning) }
                    if let detail {
                        Section("Steps") {
                            ForEach(detail.nodes) { job in
                                AdministrativeJobSummaryRow(job: job, showsChevron: false)
                                    .textSelection(.enabled)
                            }
                        }
                    } else if issue == nil { ProgressView("Loading steps…") }
                    if let actionError { Text(actionError).foregroundStyle(PrismediaColor.destructive) }
                    if detail != nil && current.isActive && issue == nil {
                        PrismediaButton("Stop Workflow", systemImage: "stop.fill", variant: .destructive, form: .fill) {
                            confirmsStop = true
                        }
                        .disabled(stopping)
                        .alert("Stop this workflow?", isPresented: $confirmsStop) {
                            Button("Stop Workflow", role: .destructive) { Task { await stop() } }
                            Button("Cancel", role: .cancel) {}
                        } message: { Text("This cancels all active steps and open waits in \(current.displayName), including any linked acquisition.") }
                    }
                }
                .prismediaScreenBackground()
                .navigationTitle("Workflow")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        PrismediaToolbarActionButton("Close", systemImage: "xmark") { dismiss() }
                    }
                }
                .task(id: phase) {
                    guard phase == .active else { return }
                    while !Task.isCancelled {
                        do {
                            let result = try await client.jobGraph(id: graph.id)
                            guard !Task.isCancelled else { return }
                            detail = result
                            issue = nil
                            if !result.graph.isActive { return }
                        } catch { if !Task.isCancelled { issue = error.localizedDescription } }
                        do { try await Task.sleep(for: .seconds(5)) } catch { return }
                    }
                }
            }
            .interactiveDismissDisabled(stopping)
        }

        private func stop() async {
            guard !stopping else { return }
            stopping = true
            defer { stopping = false }
            do {
                if try await client.cancelJobGraph(id: graph.id) { dismiss() }
                else { actionError = "No active steps remain." }
            } catch { actionError = error.localizedDescription }
        }
    }
#endif
