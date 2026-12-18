import SwiftUI

struct DashboardActivityItem: View {
    let item: EntityThumbnail
    let featured: Bool
    let service: DashboardActivityService
    var actions: ContinueService?
    var onChanged: () -> Void = {}
    let onNavigate: (EntityLink) -> Void
    @State private var enriched: DashboardActivity?

    var body: some View {
        let activity = enriched.flatMap { $0.item == item ? $0 : nil } ?? DashboardActivity(item: item)
        Group {
            if featured {
                DashboardActivityHero(activity: activity, service: actions, onChanged: onChanged, onNavigate: onNavigate)
            } else {
                DashboardActivityRow(activity: activity, onNavigate: onNavigate)
            }
        }
        .task(id: item) {
            let loaded = await service.load(item)
            guard !Task.isCancelled else { return }
            enriched = loaded
        }
    }
}

#if DEBUG
    #Preview("Resume shortcut") {
        PreviewShell(signedIn: true) {
            DashboardActivityItem(
                item: PrismediaPreviewData.book, featured: false,
                service: DashboardActivityService(loader: DashboardPreviewDetailLoader()),
                onNavigate: { _ in }
            )
        }
    }
#endif
