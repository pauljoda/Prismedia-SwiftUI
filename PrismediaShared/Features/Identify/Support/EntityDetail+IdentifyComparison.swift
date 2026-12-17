import Foundation

#if os(iOS) || os(macOS)
    extension EntityDetail {
        /// Format library values using the same comparison units as the proposal.
        var identifyComparison: [MetadataReviewField: String] {
            let draft = EntityDetailEditDraft(detail: self)
            func entries(_ values: [EntityDetailKeyValueDraft]) -> String {
                values.sorted { $0.key < $1.key }.map { "\($0.key): \($0.value)" }.joined(separator: ", ")
            }
            return [
                .title: draft.title,
                .description: draft.description,
                .classification: draft.classification,
                .studio: draft.studio?.title ?? "",
                .credits: draft.credits.map { credit in
                    credit.character.isEmpty ? credit.person.title : "\(credit.person.title) as \(credit.character)"
                }.joined(separator: ", "),
                .urls: draft.urls.map(\.value).joined(separator: ", "),
                .externalIDs: entries(draft.externalIDs),
                .positions: entries(draft.positions),
                .stats: entries(draft.stats),
            ]
        }
    }
#endif
