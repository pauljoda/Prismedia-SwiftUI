import SwiftUI

/// Review or control a task without automatically stopping another conversation.
struct AssistantTaskList: View {
    @Bindable var session: AssistantSession
    let service: any AssistantServicing
    @State private var tasks: [AssistantTaskSummary]?
    @State private var busy = false
    @State private var failed = false
    private typealias Status = PrismediaContractCodes.AssistantRunStatus

    var body: some View {
        List {
            if failed { Text("Couldn’t update tasks. Refresh to check their status.") }
            if let tasks {
                if tasks.isEmpty { Text("No recent tasks") }
                ForEach(tasks) { task in
                    Section {
                        Button {
                            session.controlsPresented = false
                            Task { await session.open(task.conversationId, using: service) }
                        } label: {
                            VStack(alignment: .leading) {
                                Text(task.title)
                                Text("\(task.status.capitalized) · \(task.modelCalls)/\(task.maxModelCalls) calls · \(task.steps.count)/\(task.maxToolCalls) steps").font(.caption)
                                if let tool = task.steps.last?["tool"]?.stringValue {
                                    Text(tool.replacingOccurrences(of: "_", with: " ").capitalized).font(.caption)
                                }
                                if task.pendingApprovals > 0 { Text("\(task.pendingApprovals) awaiting approval") }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .disabled(session.phase == .streaming)
                        if task.status == Status.paused {
                            Button("Resume") { change(.resume, task) }
                        } else if task.status == Status.running || task.status == Status.queued {
                            Button("Pause") { change(.pause, task) }
                        }
                        if [Status.queued, Status.running, Status.paused, Status.pausing].contains(task.status) {
                            Button("Stop", role: .destructive) { change(.cancel, task) }
                        }
                    }
                }
            } else if !failed { ProgressView() }
        }
        .disabled(busy)
        .navigationTitle("Tasks")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Refresh", systemImage: "arrow.clockwise") { Task { await refresh() } }.disabled(busy)
            }
        }
        .task { await refresh() }
    }

    private func refresh() async {
        do { tasks = try await service.tasks(); failed = false } catch { failed = true }
    }

    private func change(_ action: AssistantTaskAction, _ task: AssistantTaskSummary) {
        guard !busy else { return }
        busy = true
        Task {
            defer { busy = false }
            do {
                try await service.transition(action, runID: task.id)
                await refresh()
                if session.conversationID == task.conversationId && session.phase != .streaming {
                    await session.open(task.conversationId, using: service)
                }
            } catch { failed = true }
        }
    }
}

#if DEBUG
    #Preview("Tasks") {
        NavigationStack { AssistantTaskList(session: AssistantPreviewFixtures.session(), service: AssistantPreviewFixtures.Service()) }
    }
#endif
