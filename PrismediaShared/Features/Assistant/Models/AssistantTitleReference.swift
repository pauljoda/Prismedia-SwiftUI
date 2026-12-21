import Foundation

/// A title can only be opened if a catalog tool in this reply supplied its identity.
struct AssistantTitleReference: Decodable, Identifiable, Hashable {
    let id: UUID
    let title: String
    let kind: String

    var entityKind: EntityKind { EntityKind(rawValue: kind) }

    static func id(for url: URL) -> UUID? {
        let prefix = "entity:"
        guard url.absoluteString.lowercased().hasPrefix(prefix) else { return nil }
        return UUID(uuidString: String(url.absoluteString.dropFirst(prefix.count)))
    }

    static func catalog(in step: AssistantToolStep) -> [Self] {
        guard step.state == .done, let output = step.output else { return [] }
        typealias Tool = PrismediaContractCodes.AssistantToolKind
        switch step.tool {
        case Tool.getEntity:
            return output.decoded(as: Self.self).map { [$0] } ?? []
        case Tool.findTitles, Tool.listChildren, Tool.continueWatching, Tool.recentlyWatched, Tool.recentlyAdded:
            return output.decoded(as: [Self].self) ?? []
        default:
            return []
        }
    }
}
