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
    /// Titles earlier replies looked up, which this one may also link.
    var earlier: [UUID: AssistantTitleReference] = [:]
    let decide: (AssistantDecision, UUID) async throws -> Void

    var body: some View {
        let titles = earlier.merging(message.namedTitles) { $1 }
        let answers = answers(titles: titles)
        let evidence = message.evidenceByReference
        let cited = AssistantCitationText.citedReferences(in: message.texts, known: Set(evidence.keys))
        let relevant = Set(answers.values.joined().flatMap(\.linkedTitles) + cited.compactMap { evidence[$0]?.entityId })
        let results = catalogResults(relevant: relevant)
        let statsStep = statsStep(relevant: relevant)
        let numbers = Dictionary(uniqueKeysWithValues: cited.enumerated().map { ($1, $0 + 1) })
        VStack(alignment: .leading, spacing: PrismediaSpacing.medium) {
            ForEach(Array(message.parts.enumerated()), id: \.offset) { index, part in
                switch part {
                case .tool(let step):
                    AssistantToolStepRow(step: step)
                    if step.id == statsStep, let stats = AssistantToolOutputs.stats(in: step) {
                        AssistantStatsCard(stats: stats, service: service, actions: actions)
                    }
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
                case .text:
                    if let blocks = answers[index] {
                        AssistantAnswerText(blocks: blocks, numbers: numbers, titles: titles, actions: actions)
                    }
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

    /// Each visible text part's blocks, by position.
    private func answers(titles: [UUID: AssistantTitleReference]) -> [Int: [AssistantMarkdownBlock]] {
        var answers: [Int: [AssistantMarkdownBlock]] = [:]
        for case (let index, .text(_, let text)) in message.parts.enumerated()
            where !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            answers[index] = AssistantMarkdownBlock.parse(text, titles: titles)
        }
        return answers
    }

    /// The titles to show as posters. A browse step can return far more than the reply recommends, so
    /// once the reply names titles only those appear, and nothing appears early while it is written.
    private func catalogResults(relevant: Set<UUID>) -> [AssistantTitleReference] {
        guard !relevant.isEmpty || !isStreaming else { return [] }
        var seen = Set<UUID>()
        var results: [AssistantTitleReference] = []
        for case .tool(let step) in message.parts {
            for item in AssistantTitleReference.catalog(in: step)
                where generatedEntityKindDefinitions[item.entityKind] != nil
                    && (relevant.isEmpty || relevant.contains(item.id)) && seen.insert(item.id).inserted {
                results.append(item)
            }
        }
        return results
    }

    /// The totals to draw: the last ones, when the reply is about them rather than using them to choose titles.
    private func statsStep(relevant: Set<UUID>) -> String? {
        guard message.hasText else { return nil }
        for case .tool(let step) in message.parts.reversed() {
            guard let stats = AssistantToolOutputs.stats(in: step) else { continue }
            let about = relevant.isEmpty || stats.current.top.contains { relevant.contains($0.id) }
            return about && stats.current.hasTime ? step.id : nil
        }
        return nil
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

    #Preview("Library tools") {
        PreviewShell(signedIn: true) {
            ScrollView {
                VStack(alignment: .leading, spacing: PrismediaSpacing.large) {
                    ForEach(AssistantPreviewFixtures.libraryReplies) { reply in
                        AssistantReplyView(
                            message: reply, isStreaming: false, canRequest: true, requestWanted: { _ in },
                            actions: .inert, service: AssistantPreviewFixtures.Service(), decide: { _, _ in }
                        )
                    }
                }
                .padding()
            }
        }
    }
#endif
