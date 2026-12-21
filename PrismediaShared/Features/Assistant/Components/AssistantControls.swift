import SwiftUI

/// Companion controls for a conversation. Each destination loads only its own data.
struct AssistantControls: View {
    @Bindable var session: AssistantSession
    let service: any AssistantServicing
    let isAdmin: Bool
    let showsNsfw: Bool
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section("Next message") {
                    NavigationLink {
                        AssistantModelList(session: session, service: service)
                    } label: {
                        LabeledContent("Model", value: session.choice?.model ?? session.serverStatus?.model ?? String(localized: "Server default"))
                    }
                    Toggle("Extended investigation", isOn: $session.extended)
                    if session.extended {
                        Text("Up to 20 minutes and 32 model calls. Additional charges may apply.").font(.caption)
                    }
                }
                .disabled(session.phase == .streaming)
                NavigationLink("Tasks and approvals") {
                    AssistantTaskList(session: session, service: service)
                }
                let spend = session.spend
                if spend.inputTokens + spend.outputTokens > 0 || spend.incomplete || spend.usesChatGptPlan == true {
                    Section("This chat") {
                        LabeledContent("Input tokens", value: spend.inputTokens.formatted())
                        LabeledContent("Output tokens", value: spend.outputTokens.formatted())
                        if spend.knownUsd > 0 || (!spend.incomplete && spend.usesChatGptPlan != true) {
                            LabeledContent("Estimated API cost", value: spend.knownUsd.formatted(.currency(code: "USD").precision(.fractionLength(2...6))))
                        }
                        if spend.usesChatGptPlan == true { Text("Includes ChatGPT plan usage. Plan calls are excluded from API cost.").font(.caption) }
                        if spend.incomplete { Text("Some calls have no price or token count.").font(.caption) }
                    }
                }
                if isAdmin {
                    NavigationLink("AI Upgrade and usage") {
                        AssistantMonitoring(service: service, showsNsfw: showsNsfw)
                    }
                }
            }
            .navigationTitle("Assistant")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    PrismediaToolbarActionButton("Done", systemImage: "checkmark") { dismiss() }
                }
            }
        }
        #if os(macOS)
            .frame(minWidth: 400, minHeight: 380)
        #endif
    }
}

#if DEBUG
    #Preview("Controls") {
        AssistantControls(session: AssistantPreviewFixtures.session(), service: AssistantPreviewFixtures.Service(),
                          isAdmin: true, showsNsfw: false).preferredColorScheme(.dark)
    }
#endif
