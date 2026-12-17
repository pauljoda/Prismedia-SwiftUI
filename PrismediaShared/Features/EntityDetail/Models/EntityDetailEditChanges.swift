import Foundation

/// The summary and the write mask use the same differences. Editing a link
/// must not submit unrelated fields, especially ones that would become locked.
struct EntityDetailEditChanges {
    let fields: [MetadataReviewField]
    let userChanges: [String]

    init(_ draft: EntityDetailEditDraft, comparedTo original: EntityDetailEditDraft) {
        var changed: [MetadataReviewField] = []
        if draft.title != original.title { changed.append(.title) }
        if draft.description != original.description { changed.append(.description) }
        if draft.tags != original.tags { changed.append(.tags) }
        if draft.studio != original.studio { changed.append(.studio) }
        if draft.credits != original.credits { changed.append(.credits) }
        if draft.urls != original.urls { changed.append(.urls) }
        if draft.externalIDs != original.externalIDs { changed.append(.externalIDs) }
        if draft.dates != original.dates { changed.append(.dates) }
        if draft.stats != original.stats { changed.append(.stats) }
        if draft.positions != original.positions { changed.append(.positions) }
        if draft.classification != original.classification { changed.append(.classification) }
        fields = changed

        var user: [String] = []
        if draft.rating != original.rating { user.append("Rating") }
        if draft.isFavorite != original.isFavorite { user.append("Favorite") }
        if draft.isNsfw != original.isNsfw { user.append("NSFW") }
        if draft.isOrganized != original.isOrganized { user.append("Organized") }
        userChanges = user
    }

    var labels: [String] { fields.map(\.label) + userChanges }

    var protectedLabels: [String] {
        let protected: Set<MetadataReviewField> = [.title, .description, .classification, .credits]
        return fields.filter(protected.contains).map(\.label)
    }

    func fields(in section: EntityDetailEditSection) -> Set<String> {
        let main: Set<MetadataReviewField> = [.title, .description, .tags, .studio, .credits]
        return Set(fields.compactMap { field in
            main.contains(field) == (section == .main) ? field.rawValue : nil
        })
    }
}
