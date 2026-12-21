import SwiftUI

/// One deduplicated set per reply. Reuse library thumbnails, including progress and artwork.
struct AssistantTitleResults: View {
    let results: [AssistantTitleReference]
    let service: any AssistantServicing
    let actions: AssistantChatActions
    @State private var items: [UUID: EntityThumbnail] = [:]
    @State private var limit = 4

    var body: some View {
        let visible = Array(results.prefix(limit))
        VStack(alignment: .leading, spacing: PrismediaSpacing.small) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: PrismediaLayout.artworkChoiceMinimumWidth), alignment: .top)],
                      alignment: .leading, spacing: PrismediaSpacing.small) {
                ForEach(visible) { result in
                    Button { actions.open(result.id, result.entityKind) } label: {
                        if let item = items[result.id] {
                            EntityThumbnailCardView(item: item)
                        } else {
                            Text(result.title)
                                .font(PrismediaTypography.cardTitle)
                                .multilineTextAlignment(.leading)
                                .frame(maxWidth: .infinity, minHeight: PrismediaLayout.minimumHitTarget, alignment: .leading)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            if limit < results.count {
                Button("Show more") { limit += 8 }
            }
        }
        .task(id: visible) {
            let ids = visible.map(\.id).filter { items[$0] == nil }
            guard !ids.isEmpty, let fetched = try? await service.thumbnails(ids: ids), !Task.isCancelled else { return }
            for item in fetched where ids.contains(item.id) { items[item.id] = item }
        }
    }
}

#if DEBUG
    #Preview("Library results") {
        AssistantTitleResults(
            results: PrismediaPreviewData.videos.map { AssistantTitleReference(id: $0.id, title: $0.title, kind: $0.kind.rawValue) },
            service: AssistantPreviewFixtures.Service(), actions: .inert
        )
        .padding()
        .preferredColorScheme(.dark)
    }
#endif
