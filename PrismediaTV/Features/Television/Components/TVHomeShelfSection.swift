import SwiftUI

#if os(tvOS)

    struct TVHomeShelfSection: View {
        private let id: String
        private let title: String
        private let systemImage: String
        private let paper: PrismediaPaper
        private let items: [EntityThumbnail]
        private let retry: (() -> Void)?
        private let seeAll: (() -> Void)?

        init(
            shelf: TVHomeShelf,
            items: [EntityThumbnail],
            failed: Bool,
            onReload: @escaping () -> Void,
            onSelectTab: @escaping (String) -> Void
        ) {
            id = shelf.id
            title = shelf.title
            systemImage = shelf.systemImage
            paper = shelf.query.kind.map(PrismediaPaper.paper(for:)) ?? .neutral
            self.items = items
            retry = failed ? onReload : nil
            seeAll = shelf.destinationTabID.map { tabID in { onSelectTab(tabID) } }
        }

        init(pin: TVHomePinnedShelf) {
            id = "pin.\(pin.id.uuidString)"
            title = pin.title
            systemImage = "pin.fill"
            paper = .neutral
            items = pin.items
            retry = nil
            seeAll = nil
        }

        var body: some View {
            VStack(alignment: .leading, spacing: PrismediaSpacing.extraLarge) {
                header
                if let retry {
                    PrismediaButton("Try Again", action: retry)
                        .padding(.horizontal, PrismediaLayout.televisionContentInset)
                } else {
                    itemRail
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityIdentifier("tv.home.shelf.\(id)")
        }

        private var header: some View {
            HStack {
                Label {
                    Text(title)
                } icon: {
                    Image(systemName: systemImage).foregroundStyle(paper.bright)
                }
                .font(.title2.bold())
                Spacer()
                if let seeAll {
                    PrismediaButton("See All", action: seeAll)
                        .accessibilityIdentifier("tv.home.shelf.\(id).see-all")
                }
            }
            .padding(.horizontal, PrismediaLayout.televisionContentInset)
        }

        private var itemRail: some View {
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: PrismediaSpacing.section) {
                    ForEach(items) { item in
                        EntityThumbnailNavigationSurface(
                            item: item,
                            layout: .rail,
                            preferredWidth: railCardWidth(for: item)
                        )
                    }
                }
                .padding(.horizontal, PrismediaLayout.televisionContentInset)
                .padding(.vertical, PrismediaSpacing.medium)
            }
            .frame(height: 420)
        }

        private var railCardHeight: CGFloat {
            300
        }

        private func railCardWidth(for item: EntityThumbnail) -> CGFloat {
            item.thumbnailArtworkPresentation.width(forHeight: railCardHeight)
        }
    }
#endif
#if os(tvOS) && DEBUG
    #Preview("TV Home Shelf · Content · Accessibility Type") {
        PreviewShell {
            NavigationStack {
                if let shelf = TVAppCatalog.homeShelves.first(where: { $0.id == "movies" }) {
                    TVHomeShelfSection(
                        shelf: shelf,
                        items: [TVHomePreviewLoader().item, PrismediaPreviewData.series],
                        failed: false,
                        onReload: {},
                        onSelectTab: { _ in }
                    )
                }
            }
        }
        .environment(\.dynamicTypeSize, .accessibility3)
    }

    #Preview("TV Home Shelf · Failure") {
        PreviewShell {
            if let shelf = TVAppCatalog.homeShelves.first(where: { $0.id == "movies" }) {
                TVHomeShelfSection(
                    shelf: shelf,
                    items: [],
                    failed: true,
                    onReload: {},
                    onSelectTab: { _ in }
                )
            }
        }
    }
#endif
