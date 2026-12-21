import Foundation

/// Typed results read from tool steps.
enum AssistantToolOutputs {
    private struct Candidates<Item: Decodable>: Decodable {
        let candidates: [Item]
    }

    static func moments(in step: AssistantToolStep) -> [AssistantMomentCandidate] {
        guard step.tool == PrismediaContractCodes.AssistantToolKind.searchMoments, step.state == .done else { return [] }
        return step.output?.decoded(as: Candidates<AssistantMomentCandidate>.self)?.candidates ?? []
    }

    static func missingEpisodes(in step: AssistantToolStep) -> [AssistantProviderEpisode] {
        guard step.tool == PrismediaContractCodes.AssistantToolKind.searchProviderEpisodes, step.state == .done else { return [] }
        return step.output?.decoded(as: Candidates<AssistantProviderEpisode>.self)?.candidates ?? []
    }

    /// The label shown for a step.
    static func label(for step: AssistantToolStep) -> String {
        let base = switch step.tool {
        case PrismediaContractCodes.AssistantToolKind.searchMoments: String(localized: "Searched dialogue, overviews and titles")
        case PrismediaContractCodes.AssistantToolKind.findTitles: String(localized: "Looked up titles")
        case PrismediaContractCodes.AssistantToolKind.getEntity: String(localized: "Read details")
        case PrismediaContractCodes.AssistantToolKind.listChildren: String(localized: "Listed episodes")
        case PrismediaContractCodes.AssistantToolKind.probeFile: String(localized: "Checked media file details")
        case PrismediaContractCodes.AssistantToolKind.diagnosePlayback: String(localized: "Checked playback compatibility")
        case PrismediaContractCodes.AssistantToolKind.readTranscript: String(localized: "Read dialogue")
        case PrismediaContractCodes.AssistantToolKind.searchProviderEpisodes: String(localized: "Checked the provider for missing episodes")
        default: step.tool.replacingOccurrences(of: "_", with: " ")
        }
        let terms: [String]? = if case .array(let values)? = step.input?["terms"] { values.compactMap(\.stringValue) } else { nil }
        let subject = terms.map { $0.joined(separator: ", ") } ?? step.input?["query"]?.stringValue
        guard let subject, !subject.isEmpty else { return base }
        return "\(base): \(subject)"
    }
}
