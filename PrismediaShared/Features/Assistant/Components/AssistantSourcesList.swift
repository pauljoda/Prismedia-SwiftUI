import SwiftUI

/// The evidence an answer cited, numbered as in the text. Dialogue lines play from their time.
struct AssistantSourcesList: View {
    let references: [String]
    let evidence: [String: AssistantEvidence]
    let playableKinds: [UUID: EntityKind]
    let actions: AssistantChatActions

    var body: some View {
        VStack(alignment: .leading, spacing: PrismediaSpacing.small) {
            Divider()
            ForEach(Array(references.enumerated()), id: \.element) { index, ref in
                if let item = evidence[ref] {
                    HStack(alignment: .firstTextBaseline, spacing: PrismediaSpacing.small) {
                        Text("\(index + 1)")
                            .font(PrismediaTypography.numericCaption)
                            .foregroundStyle(PrismediaColor.textMuted)
                            .frame(minWidth: 16, alignment: .trailing)
                        Text("\u{201C}\(item.text)\u{201D}")
                            .font(PrismediaTypography.metadata)
                            .foregroundStyle(PrismediaColor.textSecondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        if item.kind == PrismediaContractCodes.AssistantEvidenceKind.subtitleCue,
                            let start = item.startSeconds, let entityID = item.entityId, let kind = playableKinds[entityID] {
                            Button { actions.play(entityID, kind, start) } label: {
                                Label(AssistantClock.label(start), systemImage: "play.fill")
                                    .font(PrismediaTypography.numericCaption)
                                    .foregroundStyle(PrismediaColor.info.mix(with: PrismediaColor.onMedia, by: 0.28))
                            }
                            .buttonStyle(.borderless)
                            .accessibilityLabel(Text("Play from \(AssistantClock.label(start))"))
                        }
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Sources"))
    }
}
