import SwiftUI

#if os(iOS)
    struct AdministrativeJobInspector: View {
        @Environment(\.dismiss) private var dismiss
        @Environment(PrismediaAppRouter.self) private var router
        @State private var pending: AdministrativeJobCommand?
        let job: AdministrativeJobRun
        let session: AdministrativeJobSession

        var body: some View {
            let current = session.snapshot.items.first { $0.id == job.id }
            let item = current ?? job
            NavigationStack {
                List {
                    Section(item.jobTitle) {
                        if let label = item.targetLabel { Text(label).font(.headline) }
                        LabeledContent("Status", value: item.status.capitalized)
                        if AdministrativeJobFilter.active.matches(item) {
                            ProgressView(value: Double(item.progress), total: 100) { Text("\(item.progress)%") }
                        }
                        if let message = item.message {
                            Text(message).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                        }
                        if let kind = item.targetKind.map({ EntityKind(rawValue: $0) }), kind.definition != nil,
                           let id = item.targetID.flatMap(UUID.init(uuidString:)) {
                            Button {
                                dismiss()
                                router.openLinkedEntity(EntityLink(entityID: id, kind: kind))
                            } label: {
                                Label("Open \(kind.displayLabel)", systemImage: "arrow.up.right")
                                    .frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect)
                            }
                        }
                    }
                    Section("Timing") {
                        LabeledContent("Queued", value: item.createdAt.formatted())
                        if let date = item.startedAt { LabeledContent("Started", value: date.formatted()) }
                        if let end = item.finishedAt {
                            LabeledContent("Finished", value: end.formatted())
                            let duration = Duration.seconds(max(0, end.timeIntervalSince(item.startedAt ?? item.createdAt)))
                            LabeledContent("Elapsed", value: duration.formatted(.time(pattern: .hourMinuteSecond)))
                        } else if item.isCancellable {
                            LabeledContent(item.startedAt == nil ? "Waiting" : "Elapsed") {
                                Text(item.startedAt ?? item.createdAt, style: .timer).monospacedDigit()
                            }
                        }
                        Text(item.id.uuidString).font(.caption.monospaced()).textSelection(.enabled)
                    }
                    if let current, session.refreshError == nil {
                        Section {
                            if current.isCancellable {
                                PrismediaButton("Stop Job", systemImage: "stop.fill", variant: .destructive, form: .fill) {
                                    pending = .cancel(id: current.id)
                                }
                            } else if current.canRunAgain {
                                PrismediaButton("Run Again", systemImage: "arrow.clockwise", form: .fill) {
                                    pending = .run(type: current.type)
                                }
                            }
                        }.disabled(session.isMutating)
                    } else {
                        Text("Showing the last recorded state of this job.").foregroundStyle(.secondary)
                    }
                }
                .prismediaScreenBackground()
                .navigationTitle("Job Details")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        PrismediaToolbarActionButton("Close", systemImage: "xmark") { dismiss() }
                    }
                }
                .confirmationDialog(
                    pending?.confirmationTitle ?? "Confirm", isPresented: Binding(
                        get: { pending != nil }, set: { if !$0 { pending = nil } }), titleVisibility: .visible, presenting: pending
                ) { action in
                    Button(action.actionTitle, role: item.isCancellable ? .destructive : nil) {
                        dismiss()
                        Task { await session.perform(action) }
                    }
                } message: { action in Text(action.confirmationMessage) }
            }
        }
    }
#endif
