import SwiftUI

/// One assistant reply: the steps taken, ranked moments, missing episodes, the answer and its sources.
/// Every quote and time shown was recorded by Prismedia's tools; the model can only point at it.
struct AssistantReplyView: View {
    let message: AssistantMessage
    let isStreaming: Bool
    let canRequest: Bool
    let requestWanted: (UUID) async throws -> Void
    let actions: AssistantChatActions
    var service: (any AssistantServicing)? = nil
    let decide: (AssistantDecision, UUID) async throws -> Void

    var body: some View {
        let results = catalogResults
        let titles = references(in: results)
        let evidence = message.evidenceByReference
        let cited = AssistantCitationText.citedReferences(in: message.texts, known: Set(evidence.keys))
        let numbers = Dictionary(uniqueKeysWithValues: cited.enumerated().map { ($1, $0 + 1) })
        VStack(alignment: .leading, spacing: PrismediaSpacing.medium) {
            ForEach(Array(message.parts.enumerated()), id: \.offset) { _, part in
                switch part {
                case .tool(let step):
                    AssistantToolStepRow(step: step)
                    let moments = AssistantToolOutputs.moments(in: step)
                    ForEach(Array(moments.enumerated()), id: \.element.id) { index, candidate in
                        AssistantMomentCard(candidate: candidate, rank: index + 1, actions: actions)
                    }
                    let missing = AssistantToolOutputs.missingEpisodes(in: step)
                    ForEach(Array(missing.enumerated()), id: \.element.id) { index, episode in
                        AssistantMissingEpisodeCard(
                            episode: episode, rank: index + 1, canRequest: canRequest,
                            requestWanted: requestWanted, actions: actions
                        )
                    }
                case .text(_, let text) where !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty:
                    AssistantAnswerText(text: text, numbers: numbers, titles: titles, actions: actions)
                case .proposal(let proposal):
                    AssistantApproval(proposal: proposal, decide: decide).disabled(isStreaming)
                case .notice(_, let notice):
                    Text(notice)
                        .font(PrismediaTypography.caption)
                        .foregroundStyle(PrismediaColor.textMuted)
                default:
                    EmptyView()
                }
            }

            if !results.isEmpty, let service {
                AssistantTitleResults(results: results, service: service, actions: actions)
            }

            if isStreaming && !message.hasText {
                AssistantTypingIndicator()
            }

            if let run = message.runInfo {
                if run.status == PrismediaContractCodes.AssistantRunStatus.failed {
                    Text(run.message ?? String(localized: "The assistant stopped."))
                        .font(PrismediaTypography.metadata)
                        .foregroundStyle(PrismediaColor.destructive)
                } else if run.status == PrismediaContractCodes.AssistantRunStatus.cancelled {
                    Text("Stopped")
                        .font(PrismediaTypography.caption)
                        .foregroundStyle(PrismediaColor.textMuted)
                }
            }

            if !cited.isEmpty {
                AssistantSourcesList(references: cited, evidence: evidence, playableKinds: playableKinds, actions: actions)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var catalogResults: [AssistantTitleReference] {
        var seen = Set<UUID>()
        var results: [AssistantTitleReference] = []
        for case .tool(let step) in message.parts {
            for item in AssistantTitleReference.catalog(in: step)
                where generatedEntityKindDefinitions[item.entityKind] != nil && seen.insert(item.id).inserted {
                results.append(item)
            }
        }
        return results
    }

    private func references(in results: [AssistantTitleReference]) -> [UUID: AssistantTitleReference] {
        var titles = Dictionary(uniqueKeysWithValues: results.map { ($0.id, $0) })
        for case .tool(let step) in message.parts {
            for item in AssistantToolOutputs.moments(in: step) {
                titles[item.id] = AssistantTitleReference(id: item.id, title: item.title, kind: item.kind)
            }
        }
        return titles
    }

    /// Owned search results whose dialogue can be played, by Entity.
    private var playableKinds: [UUID: EntityKind] {
        var kinds: [UUID: EntityKind] = [:]
        for case .tool(let step) in message.parts {
            for candidate in AssistantToolOutputs.moments(in: step) where candidate.owned {
                kinds[candidate.entityId] = EntityKind(rawValue: candidate.kind)
            }
        }
        return kinds
    }
}

#if DEBUG
    #Preview("Reply") {
        ScrollView {
            AssistantReplyView(
                message: AssistantPreviewFixtures.reply, isStreaming: false, canRequest: true,
                requestWanted: { _ in }, actions: .inert, decide: { _, _ in }
            )
            .padding()
        }
        .preferredColorScheme(.dark)
    }
#endif
