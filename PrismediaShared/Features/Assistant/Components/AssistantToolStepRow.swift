import SwiftUI

/// One step the assistant took, such as a search, with its result count or error.
struct AssistantToolStepRow: View {
    let step: AssistantToolStep

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: PrismediaSpacing.small) {
            Group {
                switch step.state {
                case .running: ProgressView().controlSize(.mini)
                case .done: Image(systemName: "checkmark")
                case .failed: Image(systemName: "exclamationmark.triangle")
                }
            }
            .frame(width: 14)
            .foregroundStyle(step.state == .failed ? PrismediaColor.warning : PrismediaColor.textMuted)
            Text(AssistantToolOutputs.label(for: step))
                .lineLimit(2)
            if let detail {
                Text(detail).foregroundStyle(PrismediaColor.textMuted)
            }
        }
        .font(PrismediaTypography.caption)
        .foregroundStyle(PrismediaColor.textSecondary)
        .accessibilityElement(children: .combine)
    }

    private var detail: String? {
        if step.state == .failed { return step.errorText }
        guard step.state == .done else { return nil }
        switch step.tool {
        case PrismediaContractCodes.AssistantToolKind.searchMoments:
            return String(localized: "\(AssistantToolOutputs.moments(in: step).count) found")
        case PrismediaContractCodes.AssistantToolKind.searchProviderEpisodes:
            return String(localized: "\(AssistantToolOutputs.missingEpisodes(in: step).count) missing")
        default:
            return nil
        }
    }
}

#if DEBUG
    #Preview("Tool steps") {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(AssistantPreviewFixtures.reply.parts.compactMap { if case .tool(let step) = $0 { step } else { nil } }, id: \.id) {
                AssistantToolStepRow(step: $0)
            }
        }
        .padding()
        .preferredColorScheme(.dark)
    }
#endif
