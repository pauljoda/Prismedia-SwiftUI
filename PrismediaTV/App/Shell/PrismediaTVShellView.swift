import SwiftUI

#if os(tvOS)
    struct PrismediaTVShellView: View {
        @Environment(PrismediaAppEnvironment.self) private var environment
        @Environment(PrismediaAppRouter.self) private var router
        let user: UserAccount
        let client: PrismediaAPIClient
        @State private var selectedTabID = "home"
        @State private var searchSection = TVAppCatalog.searchSections[0]
        @State private var musicSection = TVAppCatalog.musicSections[0]
        @State private var hasAdoptedInitialRouterTab = false
        @State private var tabFocusCoordinator = TVTabFocusCoordinator()
        @State private var playbackPreferences = VideoPlaybackPreferences()
        #if DEBUG
            @State private var settingsPath =
                PrismediaUITestBootstrap.tvSettingsDestination()
                .map { NavigationPath([$0]) } ?? NavigationPath()
        #else
            @State private var settingsPath = NavigationPath()
        #endif
        @FocusState private var focusedTabID: String?

        var body: some View {
            VideoPlaybackHost(
                client: client,
                preferences: playbackPreferences,
                onRestore: { _ in },
                content: { _ in
                    TabView(selection: $selectedTabID) {
                        ForEach(TVAppCatalog.tabs) { tab in
                            Tab(value: tab.id) {
                                tabNavigationContent(tab)
                            } label: {
                                Label(tab.title, systemImage: tab.systemImage)
                                    .foregroundStyle(
                                        selectedTabID == tab.id ? PrismediaColor.onAccent : PrismediaColor.onMedia
                                    )
                                    .focused($focusedTabID, equals: tab.id)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .environment(tabFocusCoordinator)
                    .modifier(TVMusicPlaybackHost(client: client))
                    .onExitCommand(perform: tabBarBackAction)
                    .onChange(of: tabFocusCoordinator.requestGeneration) { _, _ in
                        focusedTabID = selectedTabID
                    }
                    .onChange(of: selectedTabID, initial: true) { _, tabID in
                        if !hasAdoptedInitialRouterTab {
                            hasAdoptedInitialRouterTab = true
                            if let section = TVAppCatalog.musicSections.first(where: { $0.id == router.navigation.destinationID }) {
                                musicSection = section
                            }
                            let initialTabID = initialTabIDFromRouter
                            if initialTabID != tabID {
                                selectedTabID = initialTabID
                                return
                            }
                        }
                        selectRouterTab(tabID)
                    }
                }
            )
            .accessibilityIdentifier("tv.shell")
        }

        @ViewBuilder
        private func tabNavigationContent(_ tab: TVAppTab) -> some View {
            if tab.id == "account" {
                NavigationStack(path: $settingsPath) {
                    tabContent(tab)
                        .ignoresSafeArea(.container, edges: .horizontal)
                }
            } else {
                NavigationStack(path: pathBinding(for: tab)) {
                    tabContent(tab)
                        .ignoresSafeArea(.container, edges: .horizontal)
                        .prismediaEntityDestinations(
                            dependencies: detailDependencies
                        )
                }
            }
        }

        @ViewBuilder
        private func tabContent(_ tab: TVAppTab) -> some View {
            if tab.id == "home" {
                TVHomeView(client: client) { selectedTabID = $0 }
            } else if tab == TVAppCatalog.music {
                TVSectionedLibraryView(title: tab.title, sections: TVAppCatalog.musicSections, section: $musicSection) { section in
                    gridContent(section)
                }
                .onChange(of: musicSection) { _, _ in
                    if selectedTabID == tab.id { selectRouterTab(tab.id) }
                }
            } else if tab == TVAppCatalog.search {
                TVSectionedLibraryView(title: tab.title, sections: TVAppCatalog.searchSections, section: $searchSection) { section in
                    gridContent(section)
                }
            } else if tab.id == "account" {
                TVSettingsView(
                    user: user,
                    playbackPreferences: playbackPreferences,
                    administrationService: AdministrationService(client: client)
                ) {
                    Task { await environment.signOut() }
                }
            } else {
                gridContent(tab)
            }
        }

        @ViewBuilder
        private func gridContent(_ tab: TVAppTab) -> some View {
            if let query = tab.query {
                let isSearch = TVAppCatalog.searchSections.contains(tab)
                let isPlaylist = query.kind == .collection && TVAppCatalog.musicSections.contains(tab)
                let dependencies = detailDependencies
                EntityGridView(
                    configuration: EntityGridConfiguration.library(
                        destinationID: tab.id,
                        title: tab.title,
                        query: query,
                        supportsSearch: isSearch,
                        minimumColumnWidth: PrismediaLayout.televisionGridMinimumWidth
                    ),
                    loader: TVPlaybackCatalogLoader(client: client, playlistsOnly: isPlaylist),
                    horizontalContentPadding: isSearch || query.kind == .gallery || query.kind == .video || TVAppCatalog.musicSections.contains(tab)
                        ? PrismediaLayout.televisionContentInset : nil,
                    feedMediaDependencies: EntityMediaFeedDependencies(
                        detailLoader: dependencies.detailLoader,
                        sourceLoader: dependencies.imageSourceLoader,
                        videoAspectRatioLoader: dependencies.imageVideoAspectRatioLoader
                    ),
                    onOpenFeedItem: { item, mediaSequence in
                        router.open(
                            entity: item,
                            within: item.kind == .image ? mediaSequence : nil
                        )
                    },
                    actionPolicy: .library(user: user),
                    mutationService: client,
                    prefersInitialTVFocus: !isSearch && !TVAppCatalog.musicSections.contains(tab),
                    topContent: { context in
                        if TVAppCatalog.musicSections.contains(tab), context.visibleItemCount > 0 {
                            MusicLibraryPlaybackActions(context: context)
                                .fixedSize(horizontal: true, vertical: false)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.vertical, PrismediaSpacing.large)
                                .focusSection()
                        }
                    },
                    itemContent: { item, layout in
                        EntityThumbnailNavigationSurface(
                            item: item, layout: layout, intent: isPlaylist ? .audioCollection : .detail
                        )
                    }
                )
            }
        }

        private var detailDependencies: EntityDetailDependencies {
            PrismediaEntityDetailComposition.dependencies(
                client: client,
                userID: user.id,
                isAdministrator: user.isAdmin,
                onOpenIdentifyProviders: {},
                onEntityMutated: { environment.entityDidMutate() }
            )
        }

        private func pathBinding(for tab: TVAppTab) -> Binding<[EntityLink]> {
            let pathID = pathID(for: tab.id)
            return Binding(
                get: { router.path(for: pathID) },
                set: { router.setPath($0, for: pathID) }
            )
        }

        private var tabBarBackAction: (() -> Void)? {
            let pathID = pathID(for: selectedTabID)
            guard !router.path(for: pathID).isEmpty else { return nil }
            return { router.navigateBack(in: pathID) }
        }

        private func pathID(for tabID: String) -> String {
            if tabID == TVAppCatalog.music.id { return musicSection.id }
            return tabID == "home" ? "dashboard" : tabID
        }

        private func selectRouterTab(_ tabID: String) {
            if tabID == "account" { return }

            if tabID == "search" {
                router.select(
                    tab: .search,
                    availableModes: ModeCatalog.modes(for: user)
                )
                return
            }

            let destinationID = pathID(for: tabID)
            guard
                let mode = ModeCatalog.mode(containing: destinationID),
                let destination = mode.destination(id: destinationID)
            else { return }
            router.select(mode: mode, destination: destination)
        }

        private var initialTabIDFromRouter: String {
            #if DEBUG
                if let tabID = PrismediaUITestBootstrap.tvTabID() { return tabID }
            #endif
            let destinationID = router.navigation.destinationID
            if TVAppCatalog.musicSections.contains(where: { $0.id == destinationID }) {
                return TVAppCatalog.music.id
            }
            if destinationID == "dashboard" { return "home" }
            return TVAppCatalog.tabs.contains(where: { $0.id == destinationID })
                ? destinationID
                : "home"
        }
    }

    #if DEBUG
        #Preview("Prismedia TV Shell") {
            let model = PrismediaPreviewData.model(signedIn: true)
            PrismediaTVShellView(user: model.session!.user, client: model.client!)
                .environment(model)
        }
    #endif
#endif
