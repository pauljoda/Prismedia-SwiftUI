import SwiftUI

/// The lead and two shortcuts get rich progress. Older activity remains reachable without
/// displacing a pinned shelf or fetching details for the entire history.
struct DashboardActivityView: View {
    let items: [EntityThumbnail]
    let service: DashboardActivityService
    let onNavigate: (EntityLink) -> Void
    @State private var expanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: PrismediaSpacing.large) {
            ForEach(items.prefix(3)) { item in
                DashboardActivityItem(
                    item: item, featured: item.id == items.first?.id,
                    service: service, onNavigate: onNavigate
                )
                .padding(.bottom, item.id == items.first?.id ? PrismediaSpacing.medium : 0)
            }
            if items.count > 3 {
                Button(
                    expanded ? "Show less" : "More in progress",
                    systemImage: expanded ? "chevron.up" : "chevron.down"
                ) {
                    expanded.toggle()
                }
                .font(.headline)
                .frame(minHeight: PrismediaLayout.minimumHitTarget)
                .padding(.horizontal, PrismediaSpacing.extraLarge)
                .buttonStyle(.plain)
                if expanded {
                    DashboardShelfRail(items: Array(items.dropFirst(3)))
                }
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
                onNavigate: { _ in }
            )
        }
    }
#endif
