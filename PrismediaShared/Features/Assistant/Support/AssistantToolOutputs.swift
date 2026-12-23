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

    static func stats(in step: AssistantToolStep) -> AssistantStats? {
        guard step.tool == PrismediaContractCodes.AssistantToolKind.readStats, step.state == .done else { return nil }
        return step.output?.decoded(as: AssistantStats.self)
    }

    /// The label shown for a step.
    static func label(for step: AssistantToolStep) -> String {
        typealias Tool = PrismediaContractCodes.AssistantToolKind
        let base = switch step.tool {
        case Tool.searchMoments: String(localized: "Searched dialogue, overviews and titles")
        case Tool.readActivity: String(localized: "Checked AI activity")
        case Tool.recallTitles: String(localized: "Checked titles from an earlier reply")
        case Tool.findTitles: String(localized: "Looked up titles")
        case Tool.browseLibrary: String(localized: "Browsed your library")
        case Tool.readStats: String(localized: "Added up your activity")
        case Tool.getEntity: String(localized: "Read details")
        case Tool.listChildren: String(localized: "Listed contents")
        case Tool.readTranscript: String(localized: "Read dialogue")
        case Tool.searchProviderEpisodes: String(localized: "Checked the provider for missing episodes")
        case Tool.probeFile: String(localized: "Checked media file details")
        case Tool.diagnosePlayback: String(localized: "Checked playback compatibility")
        case Tool.listCollections: String(localized: "Listed your collections")
        case Tool.markWatched: String(localized: "Prepared a watched change")
        case Tool.setFavorite: String(localized: "Prepared a favorites change")
        case Tool.rateTitles: String(localized: "Prepared a rating")
        case Tool.addToCollection, Tool.removeFromCollection: String(localized: "Prepared a collection change")
        case Tool.editDetails: String(localized: "Prepared a correction")
        case Tool.investigateSeries: String(localized: "Checked series coverage")
        case Tool.requestMissingEpisodes: String(localized: "Prepared episode requests")
        case Tool.requestTitles, Tool.requestProviderTitle: String(localized: "Prepared a request")
        case Tool.findProviderTitles: String(localized: "Looked up provider titles")
        case Tool.continueWatching: String(localized: "Checked what you’re watching")
        case Tool.recentlyWatched: String(localized: "Checked what you watched recently")
        case Tool.recentlyAdded: String(localized: "Checked what’s new")
        case Tool.findSettings: String(localized: "Searched settings")
        case Tool.proposeSetting: String(localized: "Prepared a setting change")
        case Tool.findAppActions: String(localized: "Searched app actions")
        case Tool.describeAppAction: String(localized: "Read how an action works")
        case Tool.readApp: String(localized: "Read from the app")
        case Tool.proposeAppAction: String(localized: "Prepared an app change")
        default: step.tool.replacingOccurrences(of: "_", with: " ")
        }
        let terms: [String]? = if case .array(let values)? = step.input?["terms"] { values.compactMap(\.stringValue) } else { nil }
        let subject = terms.map { $0.joined(separator: ", ") } ?? step.input?["query"]?.stringValue
        guard let subject, !subject.isEmpty else { return base }
        return "\(base): \(subject)"
    }
}
