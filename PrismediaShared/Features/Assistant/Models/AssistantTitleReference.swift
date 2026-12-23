import Foundation

/// A title can only be opened if a step or card in this chat supplied its identity.
struct AssistantTitleReference: Decodable, Identifiable, Hashable {
    let id: UUID
    let title: String
    let kind: String

    var entityKind: EntityKind { EntityKind(rawValue: kind) }

    /// Some models put the kind of item before the id instead of "entity", so any plain word is accepted.
    static func id(for url: URL) -> UUID? {
        let link = url.absoluteString.wholeMatch(of: #/[A-Za-z-]+:([0-9A-Fa-f-]{36})/#)
        return link.flatMap { UUID(uuidString: String($0.1)) }
    }

    static func catalog(in step: AssistantToolStep) -> [Self] {
        guard step.state == .done, let output = step.output else { return [] }
        typealias Tool = PrismediaContractCodes.AssistantToolKind
        switch step.tool {
        case Tool.getEntity:
            return output.decoded(as: Self.self).map { [$0] } ?? []
        // Servers no longer offer the last three; saved chats still hold their results.
        case Tool.findTitles, Tool.browseLibrary, Tool.listChildren,
            Tool.continueWatching, Tool.recentlyWatched, Tool.recentlyAdded:
            return output.decoded(as: [Self].self) ?? []
        default:
            return []
        }
    }
}
