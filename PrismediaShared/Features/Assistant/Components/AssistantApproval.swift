import SwiftUI

/// A server-proposed change. Only a deliberate button press sends the bound proposal ID.
struct AssistantApproval: View {
    let proposal: AssistantProposal
    let decide: (AssistantDecision, UUID) async throws -> Void
    @State private var working = false
    @State private var expanded = false
    @State private var failed = false

    var body: some View {
        VStack(alignment: .leading, spacing: PrismediaSpacing.small) {
            Text(proposal.summary).font(.headline)
            ForEach(Array(proposal.targets.enumerated()), id: \.offset) { _, target in
                if let title = target["title"]?.stringValue {
                    Text(title)
                    if let detail = target["detail"]?.stringValue { Text(detail).font(.caption) }
                }
            }
            if let setting = proposal.values["setting"],
               let before = setting["beforeLabel"]?.stringValue, let after = setting["afterLabel"]?.stringValue {
                Text("\(before) → \(after)")
            }
            if let command = proposal.values["command"], let path = command["path"]?.stringValue {
                Text(path).font(.caption.monospaced())
            }
            Button(expanded ? "Hide details" : "Review details") { expanded.toggle() }
            if expanded { Text(proposal.details).font(.caption.monospaced()) }
            if let result = proposal.result { Text(result) }
            if failed { Text("Couldn’t update this change. Reopen the conversation to check its status.").foregroundStyle(PrismediaColor.destructive) }
            if working {
                ProgressView()
            } else if proposal.status == PrismediaContractCodes.AssistantProposalStatus.pending {
                HStack {
                    Button("Decline") { submit(.decline) }
                    Button("Approve") { submit(.approve) }
                }
            } else {
                Text(proposal.status.capitalized).font(.caption)
                if proposal.canUndo == true { Button("Undo") { submit(.undo) } }
            }
        }
        .padding()
        .background(PrismediaColor.groupedContentBackground, in: RoundedRectangle(cornerRadius: PrismediaSpacing.medium))
    }

    private func submit(_ decision: AssistantDecision) {
        guard !working else { return }
        working = true
        failed = false
        Task {
            defer { working = false }
            do { try await decide(decision, proposal.id) } catch { failed = true }
        }
    }
}

#if DEBUG
    #Preview("Pending change") {
        AssistantApproval(proposal: AssistantProposal(id: UUID(), summary: "Add to favorites", status: PrismediaContractCodes.AssistantProposalStatus.pending,
            targets: [.object(["title": .string("First Light")])], values: .object(["favorite": .bool(true)]), result: nil, canUndo: false),
            decide: { _, _ in }).preferredColorScheme(.dark)
    }
#endif
