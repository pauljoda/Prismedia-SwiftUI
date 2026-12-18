import SwiftUI

struct PersonalDiscoveryShelves: View {
    let shelves: [PersonalDiscoveryShelf]

    var body: some View {
        ForEach(Array(shelves.enumerated()), id: \.offset) { _, shelf in
            if let first = shelf.items.first {
                DashboardShelfView(
                    title: shelf.title,
                    systemImage: "sparkles",
                    colorRole: .entity(first.kind),
                    items: shelf.items,
                    onSelect: nil
                )
            }
        }
    }
}

#if DEBUG
    #Preview("Rediscover") {
        PreviewShell(signedIn: true) {
            PersonalDiscoveryShelves(shelves: [
                PersonalDiscoveryShelf(title: "Rediscover", items: PrismediaPreviewData.videos)
            ])
        }
    }
#endif
