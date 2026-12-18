import SwiftUI

/// The lead and two shortcuts get rich progress. Older activity remains reachable without
/// displacing a pinned shelf or fetching details for the entire history.
struct DashboardActivityView: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let items: [EntityThumbnail]
    let service: DashboardActivityService
    let actions: ContinueService
    let compact: Bool
    let onOpen: () -> Void
    let onChanged: (UUID) -> Void
    let onNavigate: (EntityLink) -> Void

    var body: some View {
        let shortcuts = items.dropFirst(compact ? 1 : 0).prefix(compact ? 2 : 4)
        VStack(alignment: .leading, spacing: PrismediaSpacing.small) {
            if compact, let first = items.first {
                DashboardActivityItem(
                    item: first, featured: true, service: service, actions: actions,
                    onChanged: { onChanged(first.id) }, onNavigate: onNavigate
                )
                .padding(.bottom, PrismediaSpacing.large)
            }
            DashboardSectionHeader(
                title: compact && items.count == 1 ? "Manage Continue" : "Continue", systemImage: "play.circle.fill", colorRole: .continueWatching,
                onSelect: onOpen
            )
            .padding(.horizontal, PrismediaSpacing.large)
            if !shortcuts.isEmpty {
                LazyVGrid(
                    columns: [GridItem(
                        typeSize.isAccessibilitySize ? .flexible() : .adaptive(minimum: PrismediaLayout.listColumnMinimumWidth),
                        spacing: PrismediaSpacing.medium
                    )],
                    spacing: PrismediaSpacing.medium
                ) {
                    ForEach(shortcuts) { item in
                        ActivityRow(
                            entry: ActivityEntry(item: item, event: nil), service: actions, onNavigate: onNavigate,
                            onChanged: { onChanged(item.id) }
                        )
                    }
                }
                .padding(.horizontal, PrismediaSpacing.large)
            }
        }
    }
}

#if DEBUG
    #Preview("Mixed activity") {
        PreviewShell(signedIn: true) {
            DashboardActivityView(
                items: [PrismediaPreviewData.book, PrismediaPreviewData.videos[0]],
                service: DashboardActivityService(loader: DashboardPreviewDetailLoader()),
                actions: ContinueService(loader: StatisticsPreviewLoader(), dependencies: .statisticsPreview),
                compact: true, onOpen: {}, onChanged: { _ in }, onNavigate: { _ in }
            )
        }
    }
#endif
