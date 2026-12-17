import SwiftUI

struct EntityDetailReferencedContentView: View {
    @Environment(PrismediaAppEnvironment.self) private var environment
    @Environment(PrismediaAppRouter.self) private var router
    @State private var counts: [EntityKindCount] = []
    @State private var countsIncludeNsfw = false

    let presentation: EntityDetailReferencedContentPresentation
    let loader: any EntityGridLoading

    var body: some View {
        let selected = router.relatedMediaFilters[presentation.id]
        VStack(alignment: .leading, spacing: PrismediaSpacing.large) {
            if counts.count > 1, countsIncludeNsfw == environment.allowsNsfwContent {
                EntityDetailReferenceFilters(counts: counts, selection: selected) { kind in
                    router.relatedMediaFilters[presentation.id] = kind
                }
            }
            grid(for: selected)
                .id(selected)
        }
        .id(environment.allowsNsfwContent)
        .task(id: environment.entityListRevision) {
            // A server without counts can still serve the complete related grid.
            let allowsNsfw = environment.allowsNsfwContent
            let references = (try? await loader.referenceCounts(for: presentation.id)) ?? []
            guard !Task.isCancelled, allowsNsfw == environment.allowsNsfwContent else { return }
            countsIncludeNsfw = allowsNsfw
            counts = presentation.filters(from: references)
            if let current = router.relatedMediaFilters[presentation.id],
                counts.count < 2 || !counts.contains(where: { $0.kind == current })
            {
                router.relatedMediaFilters[presentation.id] = nil
            }
        }
    }

    private func grid(for selection: EntityKind?) -> some View {
        EntityGridView(
            configuration: EntityGridConfiguration(
                title: presentation.title,
                query: presentation.query(for: selection),
                supportsSearch: true,
                pageSize: 48,
                minimumColumnWidth: minimumColumnWidth,
                availableDisplayModes: [.grid, .list],
                emptyTitle: "No Related Items",
                emptyDescription: "No linked items match this view. Try changing the filters.",
                preferencesID: presentation.preferencesID
            ),
            loader: loader,
            presentation: .embedded,
            horizontalContentPadding: 0
        ) { item, layout in
            EntityThumbnailNavigationSurface(item: item, layout: layout)
        }
        .accessibilityIdentifier("entity-detail.referenced-content")
    }

    private var minimumColumnWidth: CGFloat {
        #if os(tvOS)
            240
        #else
            150
        #endif
    }
}

#if DEBUG
    #Preview("Entity Detail Referenced Content") {
        let detail = EntityDetailPreviewFixture.detail
        let presentation = EntityDetailReferencedContentPresentation(
            detail: EntityDetail(
                id: detail.id,
                kind: .tag,
                title: "Atmospheric",
                parentEntityID: nil,
                sortOrder: nil,
                hasSourceMedia: false,
                capabilities: detail.capabilities,
                childrenByKind: [],
                relationships: []
            )
        )!

        PreviewShell {
            ScrollView {
                EntityDetailReferencedContentView(
                    presentation: presentation,
                    loader: StaticEntityGridLoader(
                        items: detail.childrenByKind.flatMap(\.entities),
                        allowsNsfwContent: true
                    )
                )
                .padding(PrismediaSpacing.extraLarge)
            }
        }
    }
#endif
