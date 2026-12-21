import SwiftUI

struct DashboardActivityView: View {
    let items: [EntityThumbnail]
    let actions: ContinueService
    let onOpen: () -> Void
    let onChanged: (UUID) -> Void
    let onNavigate: (EntityLink) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: PrismediaSpacing.small) {
            DashboardSectionHeader(
                title: "Continue", systemImage: "play.circle.fill", colorRole: .continueWatching,
                onSelect: onOpen
            )
            .padding(.horizontal, PrismediaSpacing.large)
            DashboardShelfRail(items: items) { item, width in
                ActivityThumbnail(
                    entry: ActivityEntry(item: item, event: nil), service: actions,
                    layout: .rail, preferredWidth: width, onNavigate: onNavigate,
                    onChanged: { onChanged(item.id) }
                )
            }
        }
    }
}

#if DEBUG
    #Preview("Mixed activity") {
        PreviewShell(signedIn: true) {
            DashboardActivityView(
                items: [PrismediaPreviewData.book, PrismediaPreviewData.videos[0]],
                actions: ContinueService(loader: StatisticsPreviewLoader(), dependencies: .statisticsPreview),
                onOpen: {}, onChanged: { _ in }, onNavigate: { _ in }
            )
        }
    }
#endif
