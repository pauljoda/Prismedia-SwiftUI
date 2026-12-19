import SwiftUI

struct DashboardView: View {
    #if os(iOS)
        @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif
    @Binding private var navigationPath: [EntityLink]
    @State private var snapshot = DashboardSnapshot()
    @State private var loadedRevision: Int?
    @State private var prefersVerticalBars = false
    @Environment(\.prismediaPageIsActive) private var isActive
    @Environment(\.scenePhase) private var scenePhase
    @State private var pins: [SearchPin] = []
    @State private var pinsFailed = false
    @State private var pinRefresh = 0
    private let continueService: ContinueService?
    private let onOpenActivity: ((ActivitySection) -> Void)?
    @State private var suggestions: [PersonalDiscoveryShelf] = []
    private let discovery: PersonalDiscoveryService?
    private let pinService: SearchPinService?
    private let onOpenSearch: (String, SearchHubFilterState) -> Void
    private let service: DashboardService
    private let detailDependencies: EntityDetailDependencies
    private let user: UserAccount
    @Binding private var allowsNsfwContent: Bool
    private let launchBrandNamespace: Namespace.ID?
    private let showsHero: Bool
    private let allowsHeroAutomaticAdvance: Bool
    private let reloadRevision: Int
    private let onSelectSection: (DashboardSectionDefinition) -> Void
    private let onOpenAccount: () -> Void
    private let onOpenAssistant: (() -> Void)?
    private let onOpenSettings: (() -> Void)?
    private let onSignOut: () -> Void

    init(
        loader: any DashboardLoading,
        pinService: SearchPinService? = nil,
        discovery: PersonalDiscoveryService? = nil,
        continueService: ContinueService? = nil,
        onOpenActivity: ((ActivitySection) -> Void)? = nil,
        onOpenSearch: @escaping (String, SearchHubFilterState) -> Void = { _, _ in },
        detailDependencies: EntityDetailDependencies,
        user: UserAccount,
        navigationPath: Binding<[EntityLink]> = .constant([]),
        allowsNsfwContent: Binding<Bool>,
        launchBrandNamespace: Namespace.ID? = nil,
        showsHero: Bool = false,
        allowsHeroAutomaticAdvance: Bool = true,
        reloadRevision: Int = 0,
        onSelectSection: @escaping (DashboardSectionDefinition) -> Void,
        onOpenAccount: @escaping () -> Void = {},
        onOpenAssistant: (() -> Void)? = nil,
        onOpenSettings: (() -> Void)?,
        onSignOut: @escaping () -> Void
    ) {
        _navigationPath = navigationPath
        _allowsNsfwContent = allowsNsfwContent
        service = DashboardService(loader: loader)
        self.pinService = pinService
        self.discovery = discovery
        self.continueService = continueService
        self.onOpenActivity = onOpenActivity
        self.onOpenSearch = onOpenSearch
        self.detailDependencies = detailDependencies
        self.user = user
        self.launchBrandNamespace = launchBrandNamespace
        self.showsHero = showsHero
        self.allowsHeroAutomaticAdvance = allowsHeroAutomaticAdvance
        self.reloadRevision = reloadRevision
        self.onSelectSection = onSelectSection
        self.onOpenAccount = onOpenAccount
        self.onOpenAssistant = onOpenAssistant
        self.onOpenSettings = onOpenSettings
        self.onSignOut = onSignOut
    }

    var body: some View {
        NavigationStack(path: $navigationPath) {
            Group {
                switch snapshot.state {
                case .idle, .loading:
                    PrismediaLoadingView("Loading dashboard…")

                case .content, .empty:
                    GeometryReader { viewport in
                        ScrollView {
                            LazyVStack(
                                alignment: .leading,
                                spacing: PrismediaSpacing.extraExtraLarge
                            ) {
                                if showsHero, !snapshot.featuredItems.isEmpty {
                                    DashboardHeroCarouselView(
                                        items: snapshot.featuredItems,
                                        viewportWidth: viewport.size.width,
                                        viewportHeight: viewport.size.height
                                            + viewport.safeAreaInsets.top,
                                        allowsAutomaticAdvance: allowsHeroAutomaticAdvance,
                                        onNavigate: navigate
                                    )
                                }
                                if let continueService, let onOpenActivity, !snapshot.continueItems.isEmpty {
                                    DashboardActivityView(
                                        items: snapshot.continueItems,
                                        service: DashboardActivityService(loader: detailDependencies.detailLoader),
                                        actions: continueService, compact: usesCompactHome,
                                        onOpen: { onOpenActivity(.resume) },
                                        onChanged: { id in snapshot.continueItems.removeAll { $0.id == id } },
                                        onNavigate: navigate
                                    )
                                } else {
                                    DashboardShelfView(
                                        title: "Continue",
                                        systemImage: "play.circle.fill",
                                        colorRole: .continueWatching,
                                        items: snapshot.continueItems,
                                        onSelect: nil
                                    )
                                }
                                if let pinService {
                                    if pinsFailed {
                                        Button("Retry Pinned Searches", systemImage: "arrow.clockwise") {
                                            pinRefresh &+= 1
                                        }
                                        .padding(.horizontal, PrismediaSpacing.large)
                                    }
                                    ForEach(pins) { pin in
                                        DashboardPinShelf(
                                            pin: pin,
                                            service: pinService,
                                            allowsNsfwContent: allowsNsfwContent,
                                            revision: activePinRevision,
                                            onOpen: onOpenSearch,
                                            onChange: { updated in
                                                if let updated, let index = pins.firstIndex(where: { $0.id == pin.id }) {
                                                    pins[index] = updated
                                                } else {
                                                    pins.removeAll { $0.id == pin.id }
                                                }
                                                pinRefresh &+= 1
                                            }
                                        )
                                    }
                                }
                                DashboardShelfView(
                                    title: "Recent",
                                    systemImage: "clock.arrow.circlepath",
                                    colorRole: .recent,
                                    items: snapshot.recentItems,
                                    onSelect: onOpenActivity.map { open in { open(.history) } }
                                )
                                PersonalDiscoveryShelves(shelves: suggestions)
                                ForEach(snapshot.sections) { section in
                                    DashboardShelfView(
                                        title: section.title,
                                        systemImage: section.systemImage,
                                        colorRole: section.definition.colorRole,
                                        items: section.items,
                                        onSelect: { onSelectSection(section.definition) }
                                    )
                                }
                                if snapshot.state == .empty {
                                    ContentUnavailableView(
                                        "Your Library Is Ready",
                                        systemImage: "sparkles.rectangle.stack",
                                        description: Text("New media and playback activity will appear here.")
                                    )
                                    .frame(maxWidth: .infinity, minHeight: 300)
                                }
                            }
                            .padding(.bottom, PrismediaSpacing.section)
                            .background(usesCompactHome ? PrismediaColor.background : Color.clear)
                            .frame(width: viewport.size.width, alignment: .leading)
                        }
                        .ignoresSafeArea(
                            .container,
                            edges: showsHero && !snapshot.featuredItems.isEmpty ? .top : []
                        )
                    }
                }
            }
            .prismediaScreenBackground()
            #if os(iOS)
            .navigationTitle(usesCompactHome ? "" : "Home")
            #else
            .navigationTitle("Prismedia")
            #endif
            .prismediaInlineNavigationTitle()
            .toolbar {
                #if os(iOS)
                    if usesCompactHome {
                        ToolbarItem(placement: .topBarLeading) {
                            dashboardBrandTitle
                        }
                        .sharedBackgroundVisibility(.hidden)
                        ToolbarItem(placement: .primaryAction) {
                            Button("Search", systemImage: "magnifyingglass") {
                                onOpenSearch("", SearchHubFilterState())
                            }
                        }
                        .sharedBackgroundVisibility(.hidden)
                    }
                    if let onOpenAssistant {
                        ToolbarItem(placement: .primaryAction) {
                            Button("Assistant", systemImage: "sparkles", action: onOpenAssistant)
                                .accessibilityIdentifier("dashboard.assistant")
                        }
                        .sharedBackgroundVisibility(usesCompactHome ? .hidden : .automatic)
                    }
                #elseif os(tvOS)
                    ToolbarItem(placement: .principal) {
                        dashboardBrandTitle
                    }
                #endif

                // Where bars run down the side, the account menu becomes a symbol
                // item on the shared glass so it joins them; elsewhere it stays the
                // initials avatar.
                ToolbarItem(placement: .primaryAction) {
                    PrismediaAccountMenu(
                        user: user,
                        allowsNsfwContent: $allowsNsfwContent,
                        onOpenAccount: onOpenAccount,
                        onOpenSettings: onOpenSettings,
                        onSignOut: onSignOut,
                        usesSymbolLabel: prefersVerticalBars
                    )
                }
                #if os(iOS) || os(macOS)
                    .sharedBackgroundVisibility(prefersVerticalBars ? .automatic : .hidden)
                #endif
            }
            .background {
                PrismediaVerticalBarReader { prefersVerticalBars = $0 }
            }
            #if os(iOS)
                .toolbarBackground(.hidden, for: .navigationBar)
            #endif
            .refreshable {
                await PrismediaRefreshAction.perform {
                    pinRefresh &+= 1
                    _ = await reload(preservingContent: true)
                }
            }
            .prismediaEntityDestinations(dependencies: detailDependencies)
        }
        .task(id: visibleRevision) {
            guard let revision = visibleRevision else { return }
            if loadedRevision != revision {
                if await reload(preservingContent: true) { loadedRevision = revision }
            } else if continueService != nil {
                let previous = snapshot
                let updated = await service.refreshingActivity(in: previous)
                guard !Task.isCancelled, snapshot == previous else { return }
                snapshot = updated
            }
        }
        .task(id: activePinRevision) {
            guard activePinRevision != nil, let pinService else { return }
            do {
                let loaded = try await pinService.list()
                guard !Task.isCancelled else { return }
                pins = loaded
                pinsFailed = false
            } catch {
                guard !Task.isCancelled else { return }
                pins = []
                pinsFailed = true
            }
        }
        #if os(iOS) || os(macOS)
            .task(id: activePinRevision) {
                guard let discovery, activePinRevision != nil, discovery.showsOnHome else {
                    suggestions = []
                    return
                }
                let loaded = (try? await discovery.shelves()) ?? []
                guard !Task.isCancelled else { return }
                suggestions = loaded
            }
        #endif
        .accessibilityIdentifier("shell.dashboard")
    }

    private var visibleRevision: Int? {
        if continueService != nil && (!isActive || scenePhase != .active || !navigationPath.isEmpty) { return nil }
        return reloadRevision
    }

    /// Refresh on a return to Home, on foregrounding, or after a library or pin edit.
    private var activePinRevision: Int? {
        guard isActive, scenePhase == .active, navigationPath.isEmpty else { return nil }
        return reloadRevision &+ pinRefresh
    }

    private var usesCompactHome: Bool {
        #if os(iOS)
            horizontalSizeClass == .compact && !showsHero
        #else
            false
        #endif
    }

    private var dashboardBrandTitle: some View {
        HStack(spacing: PrismediaSpacing.small) {
            dashboardBrandMark

            Text(usesCompactHome ? "PRISMEDIA" : "Prismedia")
                .font(.headline)
                .tracking(usesCompactHome ? 2.5 : 0)
                .lineLimit(1)
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
                .fixedSize()
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Prismedia")
    }

    @ViewBuilder
    private var dashboardBrandMark: some View {
        if let launchBrandNamespace {
            PrismediaBrandView(markSize: 26, isDecorative: true)
                .matchedGeometryEffect(
                    id: "prismedia.launch.brand",
                    in: launchBrandNamespace,
                    isSource: false
                )
        } else {
            PrismediaBrandView(markSize: 26, isDecorative: true)
        }
    }

    @discardableResult
    private func reload(
        preservingContent: Bool
    ) async -> Bool {
        if !preservingContent || snapshot.state == .idle {
            snapshot.state = .loading
        }
        let loaded = await service.load()
        guard !Task.isCancelled else { return false }
        snapshot = loaded
        return true
    }

    private func navigate(_ link: EntityLink) {
        navigationPath.append(link)
    }
}

#if DEBUG

    #Preview("Dashboard") {
        let detailLoader = DashboardPreviewDetailLoader()
        PreviewShell(signedIn: true) {
            DashboardView(
                loader: DashboardPreviewLoader(),
                detailDependencies: EntityDetailDependencies(
                    detailLoader: detailLoader,
                    mutator: nil,
                    collectionItemsLoader: nil,
                    readerService: nil,
                    videoPlaybackService: nil,
                    onEntityMutated: {}
                ),
                user: PrismediaPreviewData.user,
                allowsNsfwContent: .constant(false),
                onSelectSection: { _ in },
                onOpenSettings: {},
                onSignOut: {}
            )
        }
    }
#endif
