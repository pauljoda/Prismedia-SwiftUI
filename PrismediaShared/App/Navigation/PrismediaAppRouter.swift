import Foundation
import Observation
import SwiftUI

/// App-wide navigation state retained independently of the shell's adaptive
/// presentation. iPhone tabs can become an iPad or Mac sidebar without losing
/// the selected mode, per-destination paths, search task state, or playback restore
/// destination.
@Observable
@MainActor
public final class PrismediaAppRouter {
    public static let searchPathID = "search"
    public static let favoritesPathID = "favorites"

    public private(set) var navigation: AppShellNavigation
    public private(set) var selectedTab: PrismediaTabSelection
    /// Keep the active media filter when a fold rebuilds the detail stack.
    var relatedMediaFilters: [UUID: EntityKind] = [:]
    var activitySelection = ActivitySelection()
    var favoritesSelection = FavoritesSelection()
    #if os(iOS) || os(macOS)
        var calendarSelection = ReleaseCalendarSelection()
    #endif
    public var searchText: String
    public var searchFilters: SearchHubFilterState
    public private(set) var rootNavigationRevision: Int

    /// Synchronous platform handoff invoked before a shared entity link mutates
    /// the active stack. The video host uses it to request PiP while its player
    /// layer is still visible.
    @ObservationIgnored public var onWillOpenEntity: (() -> Void)?

    /// Whether the sidebar steps aside, as the tab bar does on a narrow screen.
    public var needsWholeDisplay: Bool {
        let destinationID = switch selectedTab {
        case .search: Self.searchPathID
        case .destination(let id): id
        }
        if navigationPaths[destinationID]?.last?.mediaPosition != nil { return true }
        return wholeDisplayDepths[destinationID]?.contains(pagePath(for: destinationID).count) ?? false
    }

    private var navigationPaths: [String: [EntityLink]]
    /// Paths of destinations whose pages lead to more than entities.
    private var pagePaths: [String: NavigationPath]
    /// Lengths of those paths at which their last page needs the whole display.
    private var wholeDisplayDepths: [String: Set<Int>] = [:]

    public var favoritesPath: NavigationPath { pagePath(for: Self.favoritesPathID) }

    public init(
        initialMode: AppMode = ModeCatalog.overview,
        initialDestinationID: String? = nil,
        initialSearchSelected: Bool = false
    ) {
        let navigation = AppShellNavigation(
            mode: initialMode,
            destinationID: initialDestinationID
                ?? initialMode.destinations.first?.id
                ?? "dashboard"
        )
        self.navigation = navigation
        selectedTab =
            initialSearchSelected
            ? .search
            : .destination(navigation.destinationID)
        searchText = ""
        searchFilters = SearchHubFilterState()
        rootNavigationRevision = 0
        navigationPaths = [:]
        pagePaths = [:]
    }

    public func activeMode(in availableModes: [AppMode]) -> AppMode {
        availableModes.first { $0.id == navigation.modeID }
            ?? availableModes.first
            ?? ModeCatalog.overview
    }

    public func activeTabDestinations(
        in availableModes: [AppMode]
    ) -> [AppDestination] {
        activeMode(in: availableModes)
            .tabDestinations(selectedDestinationID: navigation.destinationID)
    }

    public func select(
        tab: PrismediaTabSelection,
        availableModes: [AppMode]
    ) {
        selectedTab = tab
        guard case .destination(let destinationID) = tab else { return }
        navigation.select(
            destinationID: destinationID,
            in: activeMode(in: availableModes)
        )
    }

    /// Open a group using visible preview kinds only when no specific tab was selected.
    public func select(mode: AppMode, populatedKinds: Set<EntityKind> = []) {
        navigation.select(mode: mode, populatedKinds: populatedKinds)
        selectedTab = .destination(navigation.destinationID)
    }

    public func select(mode: AppMode, destination: AppDestination) {
        navigation.select(mode: mode, destination: destination)
        selectedTab = .destination(destination.id)
    }

    public func selectRoot(mode: AppMode, destination: AppDestination) {
        let reselectsCurrentDestination = selectedTab == .destination(destination.id)
        if reselectsCurrentDestination {
            resetPath(for: destination.id)
            rootNavigationRevision += 1
        } else {
            select(mode: mode, destination: destination)
        }
    }

    func openActivity(_ section: ActivitySection) {
        guard let destination = ModeCatalog.overview.destinations.first(where: { $0.content == .playbackStatistics }) else { return }
        resetPath(for: destination.id)
        activitySelection = ActivitySelection(section: section)
        select(mode: ModeCatalog.overview, destination: destination)
    }

    /// A shelf opens its own results, even when Browse still has a detail on the stack.
    func openSearch(query: String, filters: SearchHubFilterState) {
        navigationPaths[Self.searchPathID] = []
        searchText = query
        searchFilters = filters
        selectSearchRoot()
    }

    public func selectSearchRoot() {
        let reselectsSearch = selectedTab == .search
        if reselectsSearch {
            navigationPaths[Self.searchPathID] = []
            rootNavigationRevision += 1
        } else {
            selectedTab = .search
        }
    }

    @discardableResult
    public func selectDashboardSection(
        _ section: DashboardSectionDefinition
    ) -> Bool {
        guard
            let mode = ModeCatalog.mode(containing: section.destinationID),
            let destination = mode.destination(id: section.destinationID)
        else { return false }

        select(mode: mode, destination: destination)
        return true
    }

    public func path(for destinationID: String) -> [EntityLink] {
        navigationPaths[destinationID] ?? []
    }

    public func setPath(_ path: [EntityLink], for destinationID: String) {
        navigationPaths[destinationID] = path
    }

    public func pagePath(for destinationID: String) -> NavigationPath {
        pagePaths[destinationID] ?? NavigationPath()
    }

    public func setPagePath(_ path: NavigationPath, for destinationID: String) {
        pagePaths[destinationID] = path
        wholeDisplayDepths[destinationID]?.formIntersection(0...path.count)
    }

    /// Opens a page that only the selected destination knows how to show, such as an album of photos.
    public func open(page: some PrismediaPage) {
        guard case .destination(let destinationID) = selectedTab, Self.leadsToPages(destinationID) else { return }
        onWillOpenEntity?()
        var path = pagePath(for: destinationID)
        path.append(page)
        setPagePath(path, for: destinationID)
        if page.needsWholeDisplay { wholeDisplayDepths[destinationID, default: []].insert(path.count) }
    }

    /// Whether the pages of a destination lead to more than entities.
    private static func leadsToPages(_ destinationID: String) -> Bool {
        if destinationID == favoritesPathID { return true }
        #if os(iOS)
            return ModeCatalog.photosForAdministrators.destination(id: destinationID) != nil
        #else
            return false
        #endif
    }

    @discardableResult
    public func navigateBack(in destinationID: String) -> Bool {
        var pagePath = pagePath(for: destinationID)
        if !pagePath.isEmpty {
            pagePath.removeLast()
            setPagePath(pagePath, for: destinationID)
            return true
        }

        guard var path = navigationPaths[destinationID], !path.isEmpty else { return false }
        path.removeLast()
        navigationPaths[destinationID] = path
        return true
    }

    public func open(
        entity: EntityThumbnail,
        previewSubtitle: String? = nil,
        intent: EntityNavigationIntent = .detail,
        within mediaSequence: EntityMediaSequence? = nil
    ) {
        let link = EntityLink(
            thumbnail: entity,
            previewSubtitle: previewSubtitle,
            intent: intent,
            mediaSequence: mediaSequence
        )
        open(link: link)
    }

    public func open(link: EntityLink) {
        onWillOpenEntity?()
        let destinationID =
            switch selectedTab {
            case .search:
                Self.searchPathID
            case .destination(let destinationID):
                destinationID
            }
        if Self.leadsToPages(destinationID) {
            pagePaths[destinationID, default: NavigationPath()].append(link)
            if link.mediaPosition != nil {
                wholeDisplayDepths[destinationID, default: []].insert(pagePath(for: destinationID).count)
            }
            return
        }
        var path = path(for: destinationID)
        path.append(link)
        setPath(path, for: destinationID)
    }

    /// Opens a server link in the matching native library destination.
    public func openLinkedEntity(_ link: EntityLink) {
        guard let destinationID = link.kind.definition?.navigation?.destinationID,
              let mode = ModeCatalog.mode(containing: destinationID),
              let destination = mode.destination(id: destinationID)
        else {
            open(link: link)
            return
        }

        onWillOpenEntity?()
        select(mode: mode, destination: destination)
        var destinationPath = path(for: destinationID)
        if destinationPath.last != link {
            destinationPath.append(link)
            setPath(destinationPath, for: destinationID)
        }
    }

    public func restoreVideoPlayback(_ link: EntityLink) async {
        let destinationID = link.kind.definition?.navigation?.destinationID ?? "videos"
        guard let destination = ModeCatalog.video.destination(id: destinationID) else { return }

        select(mode: ModeCatalog.video, destination: destination)
        await Task.yield()
        guard path(for: destinationID).last != link else { return }
        setPath([link], for: destinationID)
    }

    public func reconcile(with availableModes: [AppMode]) {
        navigation.reconcile(with: availableModes)
        guard case .destination = selectedTab else { return }
        selectedTab = .destination(navigation.destinationID)
    }

    public func reset() {
        navigation = AppShellNavigation(
            mode: ModeCatalog.overview,
            destinationID: ModeCatalog.overview.destinations.first?.id ?? "dashboard"
        )
        selectedTab = .destination(navigation.destinationID)
        searchText = ""
        searchFilters = SearchHubFilterState()
        rootNavigationRevision = 0
        navigationPaths.removeAll()
        activitySelection = ActivitySelection()
        favoritesSelection = FavoritesSelection()
        #if os(iOS) || os(macOS)
            calendarSelection = ReleaseCalendarSelection()
        #endif
        relatedMediaFilters.removeAll()
        pagePaths.removeAll()
        wholeDisplayDepths.removeAll()
        onWillOpenEntity = nil
    }

    private func resetPath(for destinationID: String) {
        navigationPaths[destinationID] = []
        setPagePath(NavigationPath(), for: destinationID)
    }
}
