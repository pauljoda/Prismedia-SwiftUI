#if os(iOS)
import SwiftUI

struct DetailMetadataSheet: View {
    let presentation: DetailMetadataPresentation

    var body: some View {
        content
            .environment(\.artworkPalette, presentation.palette)
            .environment(\.artworkPrimaryAccent, presentation.palette?.primary.color ?? PrismediaColor.accent)
            .environment(\.artworkSecondaryText, presentation.palette?.secondary.color ?? PrismediaColor.textSecondary)
    }

    @ViewBuilder private var content: some View {
        let dependencies = presentation.dependencies
        switch presentation.action {
        case .edit(let edit):
            if let metadata = dependencies.metadataMutator, let loader = dependencies.entityGridLoader {
                EntityDetailEditSheet(
                    presentation: edit,
                    service: EntityDetailEditService(metadataMutator: metadata, userMetadataMutator: dependencies.mutator),
                    referenceLoader: loader,
                    onSaved: { dependencies.onEntityMutated() }
                )
            }
        case .identify(let identify):
            EntityIdentifyFlowView(
                session: identify.session, entityID: identify.entityID,
                onIdentified: { dependencies.onEntityMutated() }
            )
        }
    }
}

#if DEBUG
#Preview("Edit Movie") {
    let detail = EntityDetailPreviewFixture.detail
    let mutator = PreviewEntityDetailEditMutator(detail: detail)
    let dependencies = EntityDetailDependencies(
        detailLoader: PreviewEntityDetailLoader(detail: detail), mutator: mutator,
        collectionItemsLoader: nil, readerService: nil, videoPlaybackService: nil,
        onEntityMutated: {}, entityGridLoader: StaticEntityGridLoader(items: detail.relationships.flatMap(\.entities)),
        metadataMutator: mutator
    )
    PreviewShell {
        DetailMetadataSheet(presentation: DetailMetadataPresentation(
            action: .edit(EntityDetailEditPresentation(detail: detail)), dependencies: dependencies, palette: nil
        ))
    }
}
#endif
#endif
