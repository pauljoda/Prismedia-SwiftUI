import Foundation

struct EntityDetailReferencedContentPresentation: Hashable, Sendable {
    let id: UUID
    let title: String
    let query: EntityListQuery
    let preferencesID: String

    init?(detail: EntityDetail) {
        switch detail.kind {
        case .tag: title = "Tagged"
        case .person: title = "Credits"
        case .studio: title = "In Library"
        default: return nil
        }

        id = detail.id
        // Thumbnail counts include every incoming role. Restricting a person to
        // cast here would omit their directing and writing credits.
        let references = EntityListQuery(
            sort: PrismediaContractCodes.EntityListSort.title,
            sortDescending: false,
            referencedBy: detail.id
        )
        #if os(tvOS)
            var playable = references
            playable.kinds = TVPlaybackCatalogPolicy.relatedKinds
            playable.hasFile = true
            playable.wanted = false
            query = playable
        #else
            query = references
        #endif
        preferencesID = "entity-detail:\(detail.kind.rawValue):\(detail.id.uuidString.lowercased()):references"
    }

    func query(for kind: EntityKind?) -> EntityListQuery {
        guard let kind, permits(kind) else { return query }
        var filtered = query
        filtered.kinds = [kind]
        return filtered
    }

    func filters(from counts: [EntityKindCount]) -> [EntityKindCount] {
        counts.filter { $0.count > 0 && permits($0.kind) }
    }

    private func permits(_ kind: EntityKind) -> Bool {
        query.kinds.isEmpty || query.kinds.contains(kind)
    }
}
