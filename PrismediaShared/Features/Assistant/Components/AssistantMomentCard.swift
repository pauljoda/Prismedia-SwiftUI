import SwiftUI

/// One ranked answer: the episode or video, how strongly the evidence supports it, and its matching lines.
struct AssistantMomentCard: View {
    let candidate: AssistantMomentCandidate
    let rank: Int
    let actions: AssistantChatActions

    private var kind: EntityKind { EntityKind(rawValue: candidate.kind) }
    private var lines: [AssistantEvidence] {
        Array(candidate.evidence.filter { $0.kind != PrismediaContractCodes.AssistantEvidenceKind.title }.prefix(3))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: PrismediaSpacing.small) {
            HStack(alignment: .top, spacing: PrismediaSpacing.medium) {
                Text("\(rank)")
                    .font(PrismediaTypography.numericCaption)
                    .foregroundStyle(PrismediaColor.entityAccent(for: kind).mix(with: PrismediaColor.onMedia, by: 0.4))
                VStack(alignment: .leading, spacing: PrismediaSpacing.extraExtraSmall) {
                    if let heading {
                        Text(heading)
                            .font(PrismediaTypography.caption)
                            .foregroundStyle(PrismediaColor.textMuted)
                            .lineLimit(1)
                    }
                    Button { actions.open(candidate.entityId, kind) } label: {
                        Text(candidate.title)
                            .font(PrismediaTypography.cardTitle)
                            .foregroundStyle(PrismediaColor.textPrimary)
                            .multilineTextAlignment(.leading)
                            .lineLimit(2)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
                Text(confidenceLabel)
                    .font(PrismediaTypography.badge)
                    .foregroundStyle(confidenceColor.mix(with: PrismediaColor.onMedia, by: 0.35))
                    .padding(.horizontal, PrismediaSpacing.small)
                    .padding(.vertical, PrismediaSpacing.extraExtraSmall)
                    .background(confidenceColor.opacity(0.16), in: .rect(cornerRadius: PrismediaRadius.badge))
            }

            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                HStack(alignment: .firstTextBaseline, spacing: PrismediaSpacing.small) {
                    if candidate.owned, let start = line.startSeconds {
                        Button { actions.play(candidate.entityId, kind, start) } label: {
                            Label(AssistantClock.label(start), systemImage: "play.fill")
                                .font(PrismediaTypography.numericCaption)
                                .foregroundStyle(PrismediaColor.info.mix(with: PrismediaColor.onMedia, by: 0.28))
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel(Text("Play from \(AssistantClock.label(start))"))
                    } else {
                        Text(line.startSeconds.map(AssistantClock.label) ?? String(localized: "Overview"))
                            .font(PrismediaTypography.numericCaption)
                            .foregroundStyle(PrismediaColor.textMuted)
                    }
                    Text("\u{201C}\(line.text)\u{201D}")
                        .font(PrismediaTypography.metadata)
                        .foregroundStyle(PrismediaColor.textSecondary)
                        .lineLimit(line.kind == PrismediaContractCodes.AssistantEvidenceKind.overview ? 2 : nil)
                }
            }

            if !candidate.owned {
                Text("Not in your library")
                    .font(PrismediaTypography.caption)
                    .foregroundStyle(PrismediaColor.textMuted)
            } else if let moment = candidate.bestMomentSeconds {
                PrismediaButton(
                    String(localized: "Play from \(AssistantClock.label(moment))"),
                    systemImage: "play.fill",
                    form: .inlineAction
                ) { actions.play(candidate.entityId, kind, moment) }
            }
        }
        .padding(PrismediaSpacing.medium)
        .prismediaCard()
    }

    private var heading: String? {
        guard let series = candidate.seriesTitle else { return nil }
        guard candidate.seasonNumber != nil || candidate.episodeNumber != nil else { return series }
        let season = candidate.seasonNumber.map { String(format: "%02d", $0) } ?? "?"
        let episode = candidate.episodeNumber.map { String(format: "%02d", $0) } ?? "?"
        return "\(series) · S\(season)E\(episode)"
    }

    private var confidenceColor: Color {
        switch candidate.confidence {
        case PrismediaContractCodes.AssistantEvidenceConfidence.strong: PrismediaColor.success
        case PrismediaContractCodes.AssistantEvidenceConfidence.likely: PrismediaColor.info
        default: PrismediaColor.materialSpectrumYellow
        }
    }

    private var confidenceLabel: String {
        switch candidate.confidence {
        case PrismediaContractCodes.AssistantEvidenceConfidence.strong: String(localized: "Strong match")
        case PrismediaContractCodes.AssistantEvidenceConfidence.likely: String(localized: "Likely")
        default: String(localized: "Possible")
        }
    }
}

#if DEBUG
    #Preview("Moment card") {
        AssistantMomentCard(candidate: AssistantPreviewFixtures.moment, rank: 1, actions: .inert)
            .padding()
            .preferredColorScheme(.dark)
    }
#endif
