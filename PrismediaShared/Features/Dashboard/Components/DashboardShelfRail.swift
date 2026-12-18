import SwiftUI

struct DashboardShelfRail: View {
    let items: [EntityThumbnail]

    var body: some View {
        EntityThumbnailRail(
            items: items,
            maximumItemCount: DashboardCatalog.itemLimit,
            contentInsets: EdgeInsets(
                top: 0,
                leading: PrismediaSpacing.large,
                bottom: PrismediaSpacing.extraSmall,
                trailing: PrismediaSpacing.large
            )
        ) { item, width in
            EntityThumbnailNavigationSurface(
                item: item,
                layout: .rail,
                preferredWidth: width
            )
        }
        .environment(\.wrapsShelfTitles, true)
    }
}

#if DEBUG
    #Preview("Shelf rail") {
        PreviewShell(signedIn: true) {
            DashboardShelfRail(items: [PrismediaPreviewData.book, PrismediaPreviewData.series])
        }
    }
#endif
