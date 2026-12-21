import SwiftUI

struct DashboardShelfRail<Thumbnail: View>: View {
    let items: [EntityThumbnail]
    @ViewBuilder let thumbnail: (EntityThumbnail, CGFloat) -> Thumbnail

    var body: some View {
        EntityThumbnailRail(
            items: items,
            maximumItemCount: DashboardCatalog.itemLimit,
            contentInsets: EdgeInsets(
                top: 0,
                leading: PrismediaSpacing.large,
                bottom: PrismediaSpacing.extraSmall,
                trailing: PrismediaSpacing.large
            ),
            itemContent: thumbnail
        )
        .environment(\.wrapsShelfTitles, true)
    }
}

extension DashboardShelfRail where Thumbnail == EntityThumbnailNavigationSurface<EmptyView> {
    init(items: [EntityThumbnail]) {
        self.init(items: items) { item, width in
            EntityThumbnailNavigationSurface(item: item, layout: .rail, preferredWidth: width)
        }
    }
}

#if DEBUG
    #Preview("Shelf rail") {
        PreviewShell(signedIn: true) {
            DashboardShelfRail(items: [PrismediaPreviewData.book, PrismediaPreviewData.series])
        }
    }
#endif
