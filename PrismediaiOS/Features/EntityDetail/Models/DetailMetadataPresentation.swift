#if os(iOS)
import Foundation

/// Holds the original entity and its services while the tab or sidebar underneath is replaced.
struct DetailMetadataPresentation: Identifiable {
    let action: DetailMetadataAction
    let dependencies: EntityDetailDependencies
    let palette: ArtworkPalette?

    var id: UUID {
        switch action {
        case .edit(let edit): edit.detail.id
        case .identify(let identify): identify.entityID
        }
    }
}
#endif
