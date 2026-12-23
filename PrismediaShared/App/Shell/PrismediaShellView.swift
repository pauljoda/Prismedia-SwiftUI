import SwiftUI

/// One system-owned adaptive app shell. Compact iOS uses feature tabs, while
/// regular-width iOS and macOS expose the full sectioned destination sidebar.
public struct PrismediaShellView: View {
    @Environment(PrismediaAppEnvironment.self) private var environment
    @Environment(PrismediaAppRouter.self) private var router
    @State private var isAccountPresented = false
    @State private var playbackPreferences = VideoPlaybackPreferences()
    @State private var sidebarVisibility = PrismediaShellView.initialSidebarVisibility
    /// The fold while iPhone Duo is folded like a book; the sidebar keeps to its side.
    @State private var bookFold: CGRect?
    /// False for the first moment of the split view. The system restores the sidebar's width from the
    /// last launch into that one and gets it wrong, which leaves the sidebar floating over a dimmed page.
    @State private var hasSettledColumns = false
    #if os(iOS)
        @Environment(\.horizontalSizeClass) private var horizontalSizeClass
        @Environment(\.verticalSizeClass) private var verticalSizeClass
        @State private var attentionSheet: AttentionPresentation?
        @State private var scanRetries = AttentionScanSession()
        @State private var pictureEditor: VisualFilterPresentation?
        @State private var photosContinuity = PhotosContinuity()
    #endif
    #if os(iOS) || os(macOS)
        @Environment(\.scenePhase) private var scenePhase
        @State private var assistant = AssistantSession()
    #endif

    private let launchBrandNamespace: Namespace.ID?

    private static var initialSidebarVisibility: NavigationSplitViewVisibility {
        #if DEBUG
            if PrismediaUITestBootstrap.hidesSidebar() { return .detailOnly }
        #endif
        return .all
    }

    public init() {
        launchBrandNamespace = nil
    }

    init(launchBrandNamespace: Namespace.ID) {
        self.launchBrandNamespace = launchBrandNamespace
    }

    public var body: some View {
        Group {
            if let user = environment.session?.user, let client = environment.client {
                #if os(iOS)
                    iOSShell(user: user, client: client)
                #elseif os(tvOS)
                    PrismediaTVShellView(user: user, client: client)
                #elseif os(macOS)
                    macOSShell(user: user, client: client)
                #endif
            }
        }
        #if os(iOS) || os(macOS)
            .task(id: scenePhase == .active ? ObjectIdentifier(assistant) : nil) {
                guard scenePhase == .active, let client = environment.client else { return }
                await assistant.checkAvailability(using: PrismediaAssistantService(client: client))
            }
            .onChange(of: environment.session) { old, new in
                if old?.user.id != new?.user.id || old?.serverURL != new?.serverURL || old?.accessToken != new?.accessToken
                    || old?.user.isAdmin != new?.user.isAdmin {
                    assistant.resetForPrivacyChange()
                    assistant = AssistantSession()
                }
            }
            .onChange(of: environment.allowsNsfwContent) {
                assistant.resetForPrivacyChange()
                assistant = AssistantSession()
            }
            .modifier(MetadataSheetHost())
            .modifier(RequestSheetHost())
            .modifier(AdministrativeFilesHost())
            #if os(iOS)
                .modifier(AdministrativeJobHost())
                .modifier(AdministrativeSettingsHost())
            #endif
            .modifier(BulkEditHost())
            .modifier(MusicPlaylistEditHost())
        #endif
        .environment(\.entityThumbnailShowsText, environment.entityThumbnailShowsText)
        .onAppear { router.reconcile(with: availableModes) }
        .onChange(of: availableModes) { _, _ in
            router.reconcile(with: availableModes)
        }
        .sheet(isPresented: $isAccountPresented) {
            if let user = environment.session?.user, let client = environment.client {
                AccountView(
                    user: user,
                    service: AccountService(client: client),
                    playbackPreferences: playbackPreferences
                )
            }
        }
    }

    #if os(iOS)
        // This action opens the current conversation above the selected page, preserving its path.
        private static let assistantTab = PrismediaTabSelection.destination("assistant")
        private var showsAssistantTab: Bool {
            assistant.isAvailable == true && activeTabDestinations.count < AppMode.compactTabLimit
        }
    #endif

    private func tabView(
        user: UserAccount,
        client: PrismediaAPIClient,
        videoPlaybackSession: VideoPlaybackSession
    ) -> some View {
        let detailDependencies = PrismediaEntityDetailComposition.dependencies(
            client: client,
            userID: user.id,
            isAdministrator: user.isAdmin,
            onOpenIdentifyProviders: openIdentifyProviders,
            onEntityMutated: { environment.entityDidMutate() }
        )

        return TabView(selection: tabSelection(videoPlaybackSession: videoPlaybackSession)) {
            ForEach(activeTabDestinations) { destination in
                Tab(
                    destination.title,
                    systemImage: destination.systemImage,
                    value: PrismediaTabSelection.destination(destination.id)
                ) {
                    destinationContent(
                        destination,
                        user: user,
                        client: client,
                        detailDependencies: detailDependencies,
                        videoPlaybackSession: videoPlaybackSession
                    )
                    .environment(
                        \.prismediaPageIsActive,
                        router.selectedTab == .destination(destination.id)
                    )
                }
            }

            #if os(iOS)
                if showsAssistantTab {
                    Tab("Assistant", systemImage: "sparkles", value: Self.assistantTab) {
                        Color.clear
                    }
                    .accessibilityIdentifier("tab.assistant")
                }
            #endif

            // Browse searches from the field on its own page. The search role would also let the
            // bar turn this tab into a field, which stuck half open when Browse switched groups.
            Tab(
                "Browse",
                systemImage: "square.grid.2x2",
                value: PrismediaTabSelection.search
            ) {
                searchContent(
                    client: client,
                    detailDependencies: detailDependencies,
                    videoPlaybackSession: videoPlaybackSession
                )
                .environment(\.prismediaPageIsActive, router.selectedTab == .search)
            }
            #if os(iOS)
                .accessibilityIdentifier(BrowseTabHold.identifier)
            #endif
        }
        .prismediaAdaptiveAppTabStyle()
        .onAppear {
            router.onWillOpenEntity = {
                videoPlaybackSession.inlinePlaybackWillNavigate()
            }
        }
        .onDisappear {
            router.onWillOpenEntity = nil
        }
    }

    private func sidebarAssistantAction(videoPlaybackSession: VideoPlaybackSession) -> (() -> Void)? {
        #if os(iOS)
            guard assistant.isAvailable == true else { return nil }
            return {
                assistant.isFullPage = true
                openAssistant(videoPlaybackSession: videoPlaybackSession)
            }
        #else
            return nil
        #endif
    }

    private func wideShell(
        user: UserAccount,
        client: PrismediaAPIClient,
        videoPlaybackSession: VideoPlaybackSession
    ) -> some View {
        let detailDependencies = PrismediaEntityDetailComposition.dependencies(
            client: client,
            userID: user.id,
            isAdministrator: user.isAdmin,
            onOpenIdentifyProviders: openIdentifyProviders,
            onEntityMutated: { environment.entityDidMutate() }
        )

        return NavigationSplitView(columnVisibility: shownSidebar) {
            PrismediaSidebarView(
                sections: AppSidebarCatalog.sections(for: user),
                selection: sidebarSelection(videoPlaybackSession: videoPlaybackSession),
                foldedWidth: bookFold?.midX,
                onOpenAssistant: sidebarAssistantAction(videoPlaybackSession: videoPlaybackSession)
            )
        } detail: {
            Group {
                if hasSettledColumns {
                    wideDetail(
                        user: user,
                        client: client,
                        detailDependencies: detailDependencies,
                        videoPlaybackSession: videoPlaybackSession
                    )
                } else {
                    Color.clear.prismediaScreenBackground()
                }
            }
            .id(router.selectedTab)
            .id(router.rootNavigationRevision)
            #if os(iOS)
                .musicMiniPlayerDock()
                // The detail column's items join the side bar on iPhone Duo, so the
                // sidebar toggle lives here instead of beside the sidebar's brand.
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        PrismediaToolbarActionButton(
                            sidebarVisibility == .detailOnly ? "Show Sidebar" : "Hide Sidebar",
                            systemImage: "sidebar.leading",
                            action: toggleSidebar
                        )
                        .accessibilityIdentifier("shell.sidebar.toggle")
                    }
                    if assistant.isAvailable == true {
                        ToolbarItem(placement: .topBarLeading) {
                            PrismediaToolbarActionButton("Assistant", systemImage: "sparkles") {
                                openAssistant(videoPlaybackSession: videoPlaybackSession)
                            }
                            .accessibilityIdentifier("shell.assistant")
                        }
                    }
                }
            #elseif os(macOS)
                .toolbar {
                    if assistant.isAvailable == true {
                        ToolbarItem(placement: .primaryAction) {
                            Button("Assistant", systemImage: "sparkles") {
                                openAssistant(videoPlaybackSession: videoPlaybackSession)
                            }
                            .accessibilityIdentifier("shell.assistant")
                        }
                    }
                }
            #endif
        }
        .navigationSplitViewStyle(.balanced)
        .id(hasSettledColumns)
        .task {
            try? await Task.sleep(for: .milliseconds(10))
            hasSettledColumns = true
        }
        .onBookFoldChange { fold in
            withAnimation { bookFold = fold }
        }
        .onAppear {
            router.onWillOpenEntity = {
                videoPlaybackSession.inlinePlaybackWillNavigate()
            }
        }
        .onDisappear {
            router.onWillOpenEntity = nil
        }
    }

    @ViewBuilder
    private func wideDetail(
        user: UserAccount,
        client: PrismediaAPIClient,
        detailDependencies: EntityDetailDependencies,
        videoPlaybackSession: VideoPlaybackSession
    ) -> some View {
        switch router.selectedTab {
        case .search:
            searchContent(
                client: client,
                detailDependencies: detailDependencies,
                videoPlaybackSession: videoPlaybackSession
            )

        case .destination(let destinationID):
            if let destination = selectedDestination(id: destinationID) {
                destinationContent(
                    destination,
                    user: user,
                    client: client,
                    detailDependencies: detailDependencies,
                    videoPlaybackSession: videoPlaybackSession
                )
            } else {
                ContentUnavailableView("Page Unavailable", systemImage: "rectangle.slash")
            }
        }
    }

    private func searchContent(
        client: PrismediaAPIClient,
        detailDependencies: EntityDetailDependencies,
        videoPlaybackSession: VideoPlaybackSession
    ) -> some View {
        @Bindable var router = router

        #if os(iOS)
            let browseModes = horizontalSizeClass == .compact ? availableModes : nil
        #else
            let browseModes: [AppMode]? = nil
        #endif
        return SearchHubView(
            loader: PrismediaSearchHubLoader(client: client, browseModes: browseModes),
            pinService: SearchPinService(client: client),
            detailDependencies: detailDependencies,
            searchText: $router.searchText,
            filters: $router.searchFilters,
            navigationPath: pathBinding(
                for: PrismediaAppRouter.searchPathID,
                videoPlaybackSession: videoPlaybackSession
            ),
            modes: availableModes,
            reloadRevision: environment.contentRevision,
            onSelectMode: { mode, populatedKinds in
                videoPlaybackSession.inlinePlaybackWillNavigate()
                router.select(mode: mode, populatedKinds: populatedKinds)
            },
            onSelectDestination: { mode, destination in
                videoPlaybackSession.inlinePlaybackWillNavigate()
                router.select(mode: mode, destination: destination)
            }
        )
    }

    @ViewBuilder
    private func destinationContent(
        _ destination: AppDestination,
        user: UserAccount,
        client: PrismediaAPIClient,
        detailDependencies: EntityDetailDependencies,
        videoPlaybackSession: VideoPlaybackSession
    ) -> some View {
        switch destination.content {
        case .dashboard:
            DashboardView(
                loader: PrismediaDashboardLoader(client: client),
                pinService: SearchPinService(client: client),
                discovery: PersonalDiscoveryService(loader: client, userID: user.id, server: client.serverURL),
                continueService: ContinueService(
                    loader: PrismediaConsumptionStatisticsLoader(client: client),
                    dependencies: detailDependencies
                ),
                onOpenActivity: { section in
                    videoPlaybackSession.inlinePlaybackWillNavigate()
                    router.openActivity(section)
                },
                onOpenSearch: { query, filters in
                    videoPlaybackSession.inlinePlaybackWillNavigate()
                    router.openSearch(query: query, filters: filters)
                },
                detailDependencies: detailDependencies,
                user: user,
                navigationPath: pathBinding(
                    for: destination.id,
                    videoPlaybackSession: videoPlaybackSession
                ),
                allowsNsfwContent: Binding(
                    get: { environment.allowsNsfwContent },
                    set: { environment.setAllowsNsfwContent($0) }
                ),
                launchBrandNamespace: launchBrandNamespace,
                allowsHeroAutomaticAdvance: allowsDashboardHeroAutomaticAdvance,
                reloadRevision: environment.contentRevision,
                onSelectSection: { section in
                    videoPlaybackSession.inlinePlaybackWillNavigate()
                    router.selectDashboardSection(section)
                },
                onOpenAccount: accountAction(videoPlaybackSession: videoPlaybackSession),
                onOpenAssistant: compactAssistantAction(videoPlaybackSession: videoPlaybackSession),
                onOpenSettings: settingsAction(
                    for: user,
                    videoPlaybackSession: videoPlaybackSession
                ),
                onSignOut: {
                    Task { await environment.signOut() }
                }
            )

        case .favorites:
            FavoritesView(
                loader: PrismediaFavoritesLoader(client: client),
                discovery: PersonalDiscoveryService(loader: client, userID: user.id, server: client.serverURL),
                gridLoader: PrismediaEntityGridLoader(client: client),
                detailDependencies: detailDependencies,
                navigationPath: pagePathBinding(
                    for: PrismediaAppRouter.favoritesPathID,
                    videoPlaybackSession: videoPlaybackSession
                ),
                reloadRevision: environment.contentRevision,
                actionPolicy: libraryActionPolicy(),
                mutationService: client
            )

        case .playbackStatistics:
            ConsumptionStatisticsView(
                loader: PrismediaConsumptionStatisticsLoader(client: client),
                selection: Binding(get: { router.activitySelection }, set: { router.activitySelection = $0 }),
                detailDependencies: detailDependencies,
                navigationPath: pathBinding(
                    for: destination.id,
                    videoPlaybackSession: videoPlaybackSession
                )
            )
            .id(environment.allowsNsfwContent)

        case .administration(let administration):
            AdministrativeDestinationView(
                destination: administration,
                service: AdministrationService(client: client),
                client: client,
                user: user,
                hidesNsfw: !environment.allowsNsfwContent,
                onRestoreScheduled: { await environment.beginDatabaseRestore() },
                session: environment.session
            )

        case .entityList(let entityList):
            NavigationStack(
                path: pathBinding(
                    for: destination.id,
                    videoPlaybackSession: videoPlaybackSession
                )
            ) {
                destinationLibrary(
                    destination,
                    entityList: entityList,
                    client: client,
                    detailDependencies: detailDependencies
                )
                .prismediaEntityDestinations(dependencies: detailDependencies)
            }
            .id(destination.id)

        #if os(iOS) || os(macOS)
            case .releaseCalendar:
                let releaseCalendarPath = pathBinding(
                    for: destination.id,
                    videoPlaybackSession: videoPlaybackSession
                )
                NavigationStack(
                    path: releaseCalendarPath
                ) {
                    ReleaseCalendarView(
                        loader: PrismediaReleaseCalendarLoader(client: client),
                        navigationPath: releaseCalendarPath,
                        selection: Binding(get: { router.calendarSelection }, set: { router.calendarSelection = $0 }),
                        acquisitionService: detailDependencies.acquisitionService,
                        requestService: detailDependencies.requestActivityService
                    )
                    .id(environment.allowsNsfwContent)
                    .prismediaEntityDestinations(dependencies: detailDependencies)
                }
                .id(destination.id)

            #if os(iOS)
                case .attention:
                    if user.isAdmin {
                        NavigationStack {
                            AttentionView(
                                client: client, userID: user.id, retries: scanRetries,
                                present: { attentionSheet = $0 },
                                willNavigate: { videoPlaybackSession.inlinePlaybackWillNavigate() }
                            )
                            .id(environment.allowsNsfwContent)
                        }
                        .id(destination.id)
                    }
                case .photos(let page):
                    NavigationStack(
                        path: pagePathBinding(for: destination.id, videoPlaybackSession: videoPlaybackSession)
                    ) {
                        PhotosDestinationView(
                            destination: page,
                            photos: PhotosDependencies(
                                service: PhotosService(client: client),
                                detail: detailDependencies,
                                userID: user.id,
                                isAdministrator: user.isAdmin,
                                continuity: photosContinuity.pages(of: page),
                                isCompact: horizontalSizeClass == .compact
                            ),
                            allowsBackup: user.isAdmin || user.canCreateLibraries
                        )
                        .prismediaEntityDestinations(dependencies: detailDependencies)
                    }
                    .id(destination.id)
            #endif

            case .manage(let manage):
                ManageDestinationView(
                    destination: manage,
                    service: AdministrationService(client: client),
                    client: client,
                    detailDependencies: detailDependencies,
                    navigationPath: pathBinding(
                        for: destination.id,
                        videoPlaybackSession: videoPlaybackSession
                    ),
                    showsAdministrativeTools: user.isAdmin,
                    session: environment.session
                )
        #endif
        }
    }

    @ViewBuilder
    private func destinationLibrary(
        _ destination: AppDestination,
        entityList: EntityListDestination,
        client: PrismediaAPIClient,
        detailDependencies: EntityDetailDependencies
    ) -> some View {
        #if os(iOS) || os(macOS)
            if destination.id == "audio-collections" {
                MusicCollectionLibraryView(
                    configuration: EntityGridConfiguration.library(
                        destinationID: destination.id,
                        title: destination.title,
                        query: entityList.query,
                        supportsSearch: entityList.supportsSearch,
                        preferencesID: "audio:collections"
                    ),
                    loader: MusicCollectionCatalogLoader(
                        catalogLoader: PrismediaEntityGridLoader(client: client),
                        collectionItemsLoader: PrismediaEntityDetailLoader(client: client)
                    ),
                    actionPolicy: libraryActionPolicy(),
                    mutationService: client
                )
            } else if destination.id == "tracks" {
                MusicLibraryView(
                    configuration: EntityGridConfiguration.library(
                        destinationID: destination.id,
                        title: destination.title,
                        query: entityList.query,
                        supportsSearch: entityList.supportsSearch
                    ),
                    layout: .tracks,
                    loader: PrismediaEntityGridLoader(client: client)
                )
            } else {
                genericEntityLibrary(
                    destination,
                    entityList: entityList,
                    client: client,
                    detailDependencies: detailDependencies
                )
            }
        #else
            genericEntityLibrary(
                destination,
                entityList: entityList,
                client: client,
                detailDependencies: detailDependencies
            )
        #endif
    }

    private func genericEntityLibrary(
        _ destination: AppDestination,
        entityList: EntityListDestination,
        client: PrismediaAPIClient,
        detailDependencies: EntityDetailDependencies
    ) -> some View {
        return EntityGridView(
            configuration: EntityGridConfiguration.library(
                destinationID: destination.id,
                title: destination.title,
                query: entityList.query,
                supportsSearch: entityList.supportsSearch
            ),
            loader: PrismediaEntityGridLoader(client: client),
            feedMediaDependencies: EntityMediaFeedDependencies(
                detailLoader: detailDependencies.detailLoader,
                sourceLoader: detailDependencies.imageSourceLoader,
                videoAspectRatioLoader: detailDependencies.imageVideoAspectRatioLoader
            ),
            onOpenFeedItem: { item, mediaSequence in
                router.open(
                    entity: item,
                    within: item.kind == .image ? mediaSequence : nil
                )
            },
            actionPolicy: libraryActionPolicy(
                offersCollectionCreation: entityList.query.kind == .collection
            ),
            mutationService: client,
            topContent: { context in
                #if os(iOS) || os(macOS)
                    if entityList.query.kind == .audioLibrary || entityList.query.kind == .musicArtist {
                        MusicLibraryPlaybackActions(context: context)
                    }
                #endif
            },
            itemContent: { item, layout in
                EntityThumbnailNavigationSurface(item: item, layout: layout)
            }
        )
        .id(destination.id)
    }

    /// The signed-in user's library grid actions. The server lets every signed-in user create
    /// Collections, so creation depends only on the screen listing every Collection.
    private func libraryActionPolicy(offersCollectionCreation: Bool = false) -> EntityGridActionPolicy {
        guard let user = environment.session?.user else { return .disabled }
        return .library(user: user, offersCollectionCreation: offersCollectionCreation)
    }

    #if os(iOS)
        private func iOSShell(
            user: UserAccount,
            client: PrismediaAPIClient
        ) -> some View {
            MusicPlaybackHost {
                VideoPlaybackHost(
                    client: client,
                    preferences: playbackPreferences,
                    onRestore: restoreVideoPlayback,
                    content: { session in
                        if AppShellLayoutPolicy.usesWideShell(
                            horizontalSizeClass: horizontalSizeClass,
                            verticalSizeClass: verticalSizeClass
                        ) {
                            wideShell(
                                user: user,
                                client: client,
                                videoPlaybackSession: session
                            )
                        } else {
                            tabView(
                                user: user,
                                client: client,
                                videoPlaybackSession: session
                            )
                            .tabBarMinimizeBehavior(.onScrollDown)
                            .musicMiniPlayerDock(isEnabled: horizontalSizeClass == .regular)
                            .gesture(BrowseTabHold(enabled: user.allowNsfw) {
                                guard environment.session?.user.allowNsfw == true else { return }
                                environment.setAllowsNsfwContent(!environment.allowsNsfwContent)
                            })
                        }
                    })
            }
            // Keep one presenter through a fold. An outgoing inspector with a focused editor
            // can otherwise leave its empty sheet over the new shell.
            .modifier(AssistantPresentationHost(session: assistant, client: client, user: user))
            .photosPresentations()

            .sheet(item: $attentionSheet, onDismiss: { environment.entityDidMutate() }) { sheet in
                if let session = environment.session, session.user.isAdmin {
                    AttentionSheet(presentation: sheet, session: session)
                }
            }
            .environment(\.visualFilterPresentation, $pictureEditor)
            .fullScreenCover(item: $pictureEditor) { request in
                VisualFilterEditor(
                    session: request.session, title: request.title, scope: request.scope,
                    video: request.video, images: request.images
                )
                .onDisappear { request.session.cancel() }
            }
            // Photo covers are presented outside the video host as well.
            .environment(\.visualFilterService, client)
        }
    #endif

    /// The Home entry point on compact iOS; regular width has one in the shared toolbar.
    private func compactAssistantAction(videoPlaybackSession: VideoPlaybackSession) -> (() -> Void)? {
        #if os(iOS)
            guard assistant.isAvailable == true, !showsAssistantTab,
                !AppShellLayoutPolicy.usesWideShell(horizontalSizeClass: horizontalSizeClass, verticalSizeClass: verticalSizeClass)
            else { return nil }
            return { openAssistant(videoPlaybackSession: videoPlaybackSession) }
        #else
            return nil
        #endif
    }

    #if os(iOS) || os(macOS)
        /// Opens the assistant with whatever is playing or on screen as its context.
        private func openAssistant(videoPlaybackSession: VideoPlaybackSession) {
            guard let candidate = assistantContext(videoPlaybackSession: videoPlaybackSession),
                  let client = environment.client else {
                assistant.present(context: nil)
                return
            }
            // Playback may outlive a visibility change. Never reuse its cached title without
            // resolving the current account's visible thumbnail first.
            let session = assistant
            Task {
                let visible = try? await client.fetchEntityThumbnails(ids: [candidate.entityID])
                guard session === assistant else { return }
                let item = visible?.first { $0.id == candidate.entityID && (client.allowsNsfwContent || !$0.isNsfw) }
                session.present(context: item.map {
                    AssistantContext(entityID: $0.id, title: $0.title, positionSeconds: candidate.positionSeconds, kind: $0.kind)
                })
            }
        }

        private func assistantContext(videoPlaybackSession: VideoPlaybackSession) -> AssistantContext? {
            if let detail = videoPlaybackSession.activeVideoDetail, let controller = videoPlaybackSession.activeController {
                return AssistantContext(entityID: detail.id, title: detail.title, positionSeconds: controller.currentTime)
            }
            guard case .destination(let id) = router.selectedTab, let link = router.path(for: id).last else { return nil }
            return AssistantContext(entityID: link.entityID, title: link.thumbnailPreview?.title)
        }
    #endif

    #if os(macOS)
        private func macOSShell(
            user: UserAccount,
            client: PrismediaAPIClient
        ) -> some View {
            MacMusicPlaybackHost(client: client) {
                MacMusicPlaybackPresentationHost {
                    VideoPlaybackHost(
                        client: client,
                        preferences: playbackPreferences,
                        onRestore: restoreVideoPlayback,
                        content: { session in
                            wideShell(
                                user: user,
                                client: client,
                                videoPlaybackSession: session
                            )
                            .modifier(AssistantPresentationHost(session: assistant, client: client, user: user))
                        })
                }
            }
        }
    #endif

    private func tabSelection(
        videoPlaybackSession: VideoPlaybackSession
    ) -> Binding<PrismediaTabSelection> {
        Binding(
            get: { router.selectedTab },
            set: { newSelection in
                #if os(iOS)
                    if newSelection == Self.assistantTab {
                        assistant.isFullPage = true
                        openAssistant(videoPlaybackSession: videoPlaybackSession)
                        return
                    }
                #endif
                guard newSelection != router.selectedTab else { return }
                videoPlaybackSession.inlinePlaybackWillNavigate()
                router.select(tab: newSelection, availableModes: availableModes)
            }
        )
    }

    private func pathBinding(
        for destinationID: String,
        videoPlaybackSession: VideoPlaybackSession
    ) -> Binding<[EntityLink]> {
        Binding(
            get: { router.path(for: destinationID) },
            set: { newPath in
                guard newPath != router.path(for: destinationID) else { return }
                videoPlaybackSession.inlinePlaybackWillNavigate()
                router.setPath(newPath, for: destinationID)
            }
        )
    }

    private func pagePathBinding(
        for destinationID: String,
        videoPlaybackSession: VideoPlaybackSession
    ) -> Binding<NavigationPath> {
        Binding(
            get: { router.pagePath(for: destinationID) },
            set: { newPath in
                guard newPath != router.pagePath(for: destinationID) else { return }
                videoPlaybackSession.inlinePlaybackWillNavigate()
                router.setPagePath(newPath, for: destinationID)
            }
        )
    }

    private func restoreVideoPlayback(_ link: EntityLink) {
        Task {
            await router.restoreVideoPlayback(link)
        }
    }

    private func sidebarSelection(
        videoPlaybackSession: VideoPlaybackSession
    ) -> Binding<AppSidebarSelection?> {
        Binding(
            get: {
                switch router.selectedTab {
                case .search:
                    return .search
                case .destination(let destinationID):
                    guard
                        let mode = availableModes.first(where: {
                            $0.destination(id: destinationID) != nil
                        })
                    else { return nil }
                    return .destination(modeID: mode.id, destinationID: destinationID)
                }
            },
            set: { newSelection in
                guard let newSelection else { return }
                videoPlaybackSession.inlinePlaybackWillNavigate()

                switch newSelection {
                case .search:
                    router.selectSearchRoot()
                case .destination(let modeID, let destinationID):
                    guard
                        let mode = availableModes.first(where: { $0.id == modeID }),
                        let destination = mode.destination(id: destinationID)
                    else { return }
                    router.selectRoot(mode: mode, destination: destination)
                }
            }
        )
    }

    private var availableModes: [AppMode] {
        ModeCatalog.modes(for: environment.session?.user)
    }

    private var activeTabDestinations: [AppDestination] {
        router.activeTabDestinations(in: availableModes)
    }

    private func selectedDestination(id destinationID: String) -> AppDestination? {
        availableModes.lazy.compactMap { $0.destination(id: destinationID) }.first
    }

    private func settingsAction(
        for user: UserAccount,
        videoPlaybackSession: VideoPlaybackSession
    ) -> (() -> Void)? {
        guard user.isAdmin,
            let settings = ModeCatalog.operate.destination(id: "settings"),
            availableModes.contains(where: { $0.id == ModeCatalog.operate.id })
        else { return nil }

        return {
            videoPlaybackSession.inlinePlaybackWillNavigate()
            router.select(mode: ModeCatalog.operate, destination: settings)
        }
    }

    private func accountAction(videoPlaybackSession: VideoPlaybackSession) -> () -> Void {
        {
            videoPlaybackSession.inlinePlaybackWillNavigate()
            isAccountPresented = true
        }
    }

    /// The sidebar as it was left, except on pages that need the whole display.
    private var shownSidebar: Binding<NavigationSplitViewVisibility> {
        Binding {
            router.needsWholeDisplay ? .detailOnly : sidebarVisibility
        } set: { visibility in
            if !router.needsWholeDisplay { sidebarVisibility = visibility }
        }
    }

    private func toggleSidebar() {
        withAnimation {
            sidebarVisibility = sidebarVisibility == .detailOnly ? .all : .detailOnly
        }
    }

    private func openIdentifyProviders() {
        guard let destination = ModeCatalog.operate.destination(id: "plugins") else {
            return
        }
        router.select(mode: ModeCatalog.operate, destination: destination)
    }

    private var allowsDashboardHeroAutomaticAdvance: Bool {
        #if DEBUG
            !PrismediaUITestBootstrap.disablesDashboardHeroAutoAdvance()
        #else
            true
        #endif
    }
}

#if DEBUG && os(iOS)
    #Preview("Native Shell · Overview") {
        PreviewShell(
            signedIn: true,
            initialMode: ModeCatalog.overview,
            initialSelection: "dashboard"
        ) {
            PrismediaShellView()
        }
    }

    #Preview("Native Shell · Audio") {
        PreviewShell(
            signedIn: true,
            initialMode: ModeCatalog.audio,
            initialSelection: "albums"
        ) {
            PrismediaShellView()
        }
    }

    #Preview("Native Shell · Search Selected") {
        PreviewShell(
            signedIn: true,
            initialMode: ModeCatalog.overview,
            initialSelection: "dashboard",
            initialSearchSelected: true
        ) {
            PrismediaShellView()
        }
    }
#endif
