import SwiftUI

public struct EntityGridView<TopContent: View, ItemContent: View>: View {
    @Environment(PrismediaAppEnvironment.self) private var environment
    #if os(iOS)
        @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif
    @Environment(\.prismediaPageIsActive) private var pageIsActive
    @Environment(\.scenePhase) private var scenePhase
    @State private var snapshot: EntityGridSnapshot
    @State private var searchText = ""
    @State private var filtersPresented = false
    @State private var displayMode: EntityGridDisplayMode
    @State private var density: EntityGridDensity
    @State private var pageSize: Int
    @State private var showsThumbnailTextOverride: Bool?
    @State private var presets: [EntityGridPreset]
    @State private var presetName = ""
    @State private var savePresetPresented = false
    @State private var selection = EntityGridSelectionState()
    @State private var actionInFlight: EntityGridSelectionAction?
    @State private var actionConfirmation: EntityGridActionConfirmation?
    @State private var mutationFailures: [EntityGridMutationFailure] = []
    @State private var mutationFailureAlertPresented = false
    #if os(iOS) || os(macOS)
        @Environment(PrismediaAppRouter.self) private var router
        @Environment(BulkEditSession.self) private var bulkEdit: BulkEditSession?
        @State private var collectionSheetPresented = false
        @State private var collectionSheetReferences: [CollectionEntityReference] = []
        @State private var newCollectionSheetPresented = false
    #endif
    #if os(tvOS)
        @Environment(TVTabFocusCoordinator.self) private var tabFocusCoordinator
        @Environment(\.resetFocus) private var resetFocus
        @State private var lastFocusedItemID: UUID?
        @State private var tvCollectionOptions: [EntityThumbnail] = []
        @State private var tvCollectionOptionsAreLoading = false
        @State private var tvCollectionOptionsLoadFailed = false
        @FocusState private var tvGridFocus: TVGridFocus?
        @Namespace private var tvGridFocusNamespace
    #endif

    private let configuration: EntityGridConfiguration
    private let presentation: EntityGridPresentation
    private let service: EntityGridService
    private let controlCatalog: EntityGridControlCatalog
    private let preferencesStore: EntityGridPreferencesStore
    private let horizontalContentPadding: CGFloat
    private let feedMediaDependencies: EntityMediaFeedDependencies?
    private let onOpenFeedItem: ((EntityThumbnail, EntityMediaSequence) -> Void)?
    private let automaticRefreshInterval: Duration?
    private let actionPolicy: EntityGridActionPolicy
    private let mutationService: (any EntityGridMutationServicing)?
    private let prefersInitialTVFocus: Bool
    /// Off where the grid sits below another control and cannot reach the top of the screen.
    private let showsPaper: Bool
    private let topContent: (EntityGridTopContentContext) -> TopContent
    private let itemContent: (EntityThumbnail, EntityThumbnailLayout) -> ItemContent

    public init(
        configuration: EntityGridConfiguration,
        loader: any EntityGridLoading,
        presentation: EntityGridPresentation = .screen,
        preferencesStore: EntityGridPreferencesStore = .standard,
        horizontalContentPadding: CGFloat? = nil,
        feedMediaDependencies: EntityMediaFeedDependencies? = nil,
        onOpenFeedItem: ((EntityThumbnail, EntityMediaSequence) -> Void)? = nil,
        automaticRefreshInterval: Duration? = nil,
        startsInSelectionMode: Bool = false,
        actionPolicy: EntityGridActionPolicy = .disabled,
        mutationService: (any EntityGridMutationServicing)? = nil,
        prefersInitialTVFocus: Bool = false,
        showsPaper: Bool = true,
        @ViewBuilder topContent: @escaping (EntityGridTopContentContext) -> TopContent,
        @ViewBuilder itemContent: @escaping (EntityThumbnail, EntityThumbnailLayout) -> ItemContent
    ) {
        self.configuration = configuration
        self.presentation = presentation
        service = EntityGridService(loader: loader)
        controlCatalog = EntityGridControlCatalog(query: configuration.query)
        self.preferencesStore = preferencesStore
        self.horizontalContentPadding =
            horizontalContentPadding
            ?? (presentation == .screen ? PrismediaSpacing.extraLarge : 0)
        self.feedMediaDependencies = feedMediaDependencies
        self.onOpenFeedItem = onOpenFeedItem
        self.automaticRefreshInterval = automaticRefreshInterval
        self.actionPolicy = actionPolicy
        self.mutationService = mutationService
        self.prefersInitialTVFocus = prefersInitialTVFocus
        self.showsPaper = showsPaper
        self.topContent = topContent
        self.itemContent = itemContent
        let restoredPreferences = preferencesStore.load(for: configuration.preferencesID)
        let restoredControls = restoredPreferences?.controls(baselineQuery: configuration.query)
        _displayMode = State(
            initialValue: configuration.resolvedDisplayMode(
                restoring: restoredPreferences?.displayMode
            )
        )
        _density = State(initialValue: restoredPreferences?.density ?? .standard)
        _pageSize = State(initialValue: restoredPreferences?.pageSize ?? configuration.pageSize)
        _showsThumbnailTextOverride = State(
            initialValue: restoredPreferences?.showsThumbnailTextOverride
        )
        _presets = State(initialValue: preferencesStore.loadPresets(for: configuration.preferencesID))
        _selection = State(
            initialValue: EntityGridSelectionState(
                isActive: startsInSelectionMode && actionPolicy.selectionEnabled
            )
        )
        _snapshot = State(
            initialValue: EntityGridSnapshot(
                configuration: configuration,
                restoredControls: restoredControls
            )
        )
    }

    public var body: some View {
        presentedContent
            #if os(macOS)
                .onExitCommand {
                    if selection.isActive, actionInFlight == nil {
                        exitSelection()
                    }
                }
            #endif
            .sheet(isPresented: $filtersPresented) {
                EntityGridControlsView(
                    controls: snapshot.controls,
                    catalog: controlCatalog,
                    defaultFilters: configuration.defaultFilters,
                    loadLibraries: service.imageLibraries
                ) { controls in
                    Task { await applyControls(controls) }
                }
            }
            .alert("Save Grid Preset", isPresented: $savePresetPresented) {
                TextField("Preset name", text: $presetName)
                Button("Cancel", role: .cancel) { presetName = "" }
                Button("Save") { savePreset() }
                    .disabled(presetName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            } message: {
                Text("Save the current sort, filters, layout, density, card style, and page size.")
            }
            .confirmationDialog(
                actionConfirmation?.title ?? "Confirm Action",
                isPresented: actionConfirmationPresented,
                titleVisibility: .visible
            ) {
                if let confirmation = actionConfirmation {
                    Button(
                        confirmation.isDestructive ? "Continue" : "Apply",
                        role: confirmation.isDestructive ? .destructive : nil
                    ) {
                        Task { await perform(confirmation.action) }
                    }
                    Button("Cancel", role: .cancel) {}
                }
            } message: {
                Text(actionConfirmation?.message ?? "")
            }
            .alert("Some Items Couldn’t Be Updated", isPresented: mutationFailurePresented) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(mutationFailureMessage)
            }
            #if os(iOS) || os(macOS)
                .sheet(isPresented: $collectionSheetPresented) {
                    AddToCollectionSheet(items: collectionSheetReferences) { result in
                        receiveMutationResult(result)
                    }
                }
                .sheet(isPresented: $newCollectionSheetPresented) {
                    if let client = environment.client {
                        NewCollectionSheet(creator: client, onCreated: openCreatedCollection)
                    }
                }
            #endif
            .task(id: searchText) {
                guard configuration.supportsSearch else { return }
                try? await Task.sleep(for: .milliseconds(300))
                guard !Task.isCancelled else { return }
                await searchIfChanged()
            }
            .onChange(of: searchText) { _, newValue in
                guard
                    configuration.supportsSearch,
                    newValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                    snapshot.activeSearch != nil
                else { return }

                Task { await submitSearch() }
            }
            .task(id: configuration.preferencesID) {
                await loadIfNeeded()
            }
            .task(id: automaticRefreshIsActive) {
                guard automaticRefreshIsActive, let automaticRefreshInterval else { return }
                while automaticRefreshIsActive {
                    do { try await Task.sleep(for: automaticRefreshInterval) } catch { return }
                    guard !Task.isCancelled, automaticRefreshIsActive else { return }
                    await refresh()
                }
            }
            #if os(tvOS)
                .task {
                    await loadTVCollectionOptionsIfNeeded()
                }
                .defaultFocus($tvGridFocus, defaultTVGridFocus)
                .focusScope(tvGridFocusNamespace)
                .onChange(of: tvGridFocus) { _, focus in
                    guard case .item(let itemID) = focus else { return }
                    lastFocusedItemID = itemID
                }
                .onAppear(perform: restoreTVGridFocusIfNeeded)
                .onChange(of: snapshot.items.map(\.id)) {
                    restoreTVGridFocusIfNeeded()
                }
            #endif
            .onChange(of: environment.entityListRevision) { _, _ in
                Task { await refresh() }
            }
            .accessibilityIdentifier(
                presentation == .screen ? "entity.grid" : "entity.grid.embedded"
            )
    }

    @ViewBuilder
    private var presentedContent: some View {
        switch presentation {
        case .screen:
            screenContent
        case .embedded:
            embeddedContent
        }
    }

    private var automaticRefreshIsActive: Bool {
        automaticRefreshInterval != nil && pageIsActive && scenePhase == .active
    }

    private var compactLibrary: Bool {
        #if os(iOS)
            presentation == .screen && horizontalSizeClass == .compact
        #else
            false
        #endif
    }

    /// Keep the toolbar stable during reloads. Empty and failed grids have no count row.
    private var showsSortByCount: Bool {
        guard compactLibrary else { return false }
        switch snapshot.state {
        case .idle, .loading, .content: return true
        case .empty, .failed: return false
        }
    }

    /// A library of one kind wears that kind's paper. Mixed lists stay neutral.
    private var paper: PrismediaPaper {
        configuration.query.kind.map(PrismediaPaper.paper(for:)) ?? .neutral
    }

    private var screenContent: some View {
        Group {
            switch snapshot.state {
            case .idle, .loading:
                PrismediaLoadingView("Loading \(configuration.title.lowercased())…")

            case .content, .empty, .failed:
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: PrismediaSpacing.large) {
                        #if os(tvOS)
                            TVEntityGridHeader(
                                title: configuration.title,
                                systemImage: configuration.query.kind?.thumbnailFallbackSystemImage,
                                focus: $tvGridFocus,
                                onMove: moveFromTVGridHeader,
                                sortMenu: { sortMenu },
                                filterButton: { filterButton },
                                displayMenu: { displayMenu }
                            )
                            .padding(.horizontal, horizontalContentPadding)
                        #endif

                        if let errorMessage = snapshot.errorMessage {
                            errorBanner(errorMessage)
                                .padding(.horizontal, horizontalContentPadding)
                        }

                        if !mutationFailures.isEmpty {
                            EntityGridMutationFailureBanner(failures: mutationFailures)
                                .padding(.horizontal, horizontalContentPadding)
                        }

                        #if os(tvOS)
                            if snapshot.state == .content {
                                contentGrid
                            }
                        #else
                            stateContent
                        #endif
                    }
                    .padding(.top, compactLibrary ? PrismediaSpacing.extraSmall : PrismediaSpacing.extraLarge)
                    .padding(.bottom, PrismediaSpacing.extraLarge)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .refreshable {
                    await refresh()
                }
                .scrollBounceBehavior(.always, axes: .vertical)
                #if os(tvOS)
                    // A message sits in the middle of the room below the paper, not up against it.
                    .overlay {
                        if snapshot.state != .content {
                            stateContent
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .padding(.top, PrismediaLayout.paperHeaderHeight)
                                .ignoresSafeArea()
                        }
                    }
                #endif
            }
        }
        .environment(\.prismediaPaper, paper)
        .prismediaScreenBackground()
        .environment(\.prismediaPaper, showsPaper ? paper : .neutral)
        #if os(tvOS)
            .navigationTitle("")
        #else
            .navigationTitle(selection.isActive ? "\(selection.selectedIDs.count) Selected" : configuration.title)
        #endif
        .prismediaInlineNavigationTitle()
        .toolbar {
            #if !os(tvOS)
                if selection.isActive {
                    EntityGridSelectionToolbar(
                        selectedCount: selection.selectedIDs.count,
                        collectionEligibleCount: selectedCollectionReferences.count,
                        availableBuiltInActions: availableBuiltInActions,
                        customActions: availableCustomActions,
                        markNsfwValue: actionPolicy.nsfwMutationValue(for: selectedItems),
                        isProcessing: actionInFlight != nil,
                        onSelectAll: selectAllVisible,
                        onClear: clearSelection,
                        onAction: requestAction,
                        editEligibleCount: bulkEditTargets.count,
                        interruptedEdit: gridEditor?.interrupted == true,
                        onEditSelected: editSelected,
                        onReviewEdit: reviewBulkEdit
                    )

                    ToolbarSpacer(.fixed, placement: trailingToolbarPlacement)

                    ToolbarItem(placement: trailingToolbarPlacement) {
                        selectionToggleButton
                    }
                } else {
                    if actionPolicy.selectionEnabled {
                        ToolbarItem(placement: trailingToolbarPlacement) {
                            selectionToggleButton
                        }

                        ToolbarSpacer(.fixed, placement: trailingToolbarPlacement)
                    }

                    ToolbarItemGroup(placement: trailingToolbarPlacement) {
                        displayMenu
                        if !showsSortByCount {
                            sortMenu
                        }
                        filterButton
                    }
                }
            #endif
        }
        .modifier(
            EntityGridSearchModifier(
                isEnabled: configuration.supportsSearch,
                text: $searchText,
                onSubmit: {
                    Task { await submitSearch() }
                }
            )
        )
    }

    private var embeddedContent: some View {
        VStack(alignment: .leading, spacing: PrismediaSpacing.large) {
            embeddedHeader
                .padding(.horizontal, horizontalContentPadding)

            if let errorMessage = snapshot.errorMessage {
                errorBanner(errorMessage)
                    .padding(.horizontal, horizontalContentPadding)
            }

            if !mutationFailures.isEmpty {
                EntityGridMutationFailureBanner(failures: mutationFailures)
                    .padding(.horizontal, horizontalContentPadding)
            }

            switch snapshot.state {
            case .idle, .loading:
                ProgressView("Loading \(configuration.title.lowercased())…")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, PrismediaSpacing.extraExtraLarge)
            case .content, .empty, .failed:
                stateContent
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var embeddedHeader: some View {
        HStack(alignment: .center, spacing: PrismediaSpacing.medium) {
            Text(configuration.title)
                .font(.title3.bold())
                .foregroundStyle(PrismediaColor.textPrimary)
                .accessibilityAddTraits(.isHeader)

            Text(String(snapshot.totalCount))
                .font(.caption.monospacedDigit())
                .foregroundStyle(PrismediaColor.textMuted)

            Spacer(minLength: PrismediaSpacing.medium)

            #if os(tvOS)
                sortMenu
                    .buttonStyle(.glass)
                    .focused($tvGridFocus, equals: .sort)
                filterButton
                    .buttonStyle(.glass)
                    .focused($tvGridFocus, equals: .filter)
                displayMenu
                    .buttonStyle(.glass)
                    .focused($tvGridFocus, equals: .display)
                if actionPolicy.selectionEnabled {
                    selectionToggleButton
                        .buttonStyle(.glass)
                }
            #else
                displayMenu
                sortMenu
                filterButton
                if actionPolicy.selectionEnabled {
                    selectionToggleButton
                }
            #endif
        }
        .controlSize(.small)
        #if os(tvOS)
            .onMoveCommand(perform: moveFromTVGridHeader)
        #endif
    }

    @ViewBuilder
    private var stateContent: some View {
        if snapshot.state == .content {
            contentGrid
        } else if snapshot.state == .empty {
            let filtered = compactLibrary && snapshot.controls.filters != configuration.defaultFilters
            ContentUnavailableView {
                if filtered {
                    Label("No Matches", systemImage: "line.3.horizontal.decrease.circle")
                } else {
                    Label(configuration.emptyTitle, systemImage: "square.grid.2x2")
                }
            } description: {
                Text(filtered ? "No items match the current filters." : emptyDescription)
            } actions: {
                if filtered {
                    PrismediaButton("Reset Filters", systemImage: "arrow.counterclockwise") {
                        var controls = snapshot.controls
                        controls.filters = configuration.defaultFilters
                        Task { await applyControls(controls) }
                    }
                }
                newCollectionButton
            }
            .frame(maxWidth: .infinity, minHeight: 280)
            .padding(.horizontal, horizontalContentPadding)
        } else if case .failed(let message) = snapshot.state {
            ContentUnavailableView {
                Label("Couldn’t Load \(configuration.title)", systemImage: "wifi.exclamationmark")
            } description: {
                Text(message)
            } actions: {
                PrismediaButton("Try Again", variant: .prominent) {
                    Task { await loadFirstPage(preservingContent: false) }
                }
            }
            .frame(maxWidth: .infinity, minHeight: 280)
            .padding(.horizontal, horizontalContentPadding)
        }
    }

    private var contentGrid: some View {
        VStack(alignment: .leading, spacing: compactLibrary ? PrismediaSpacing.small : PrismediaSpacing.large) {
            topContent(
                EntityGridTopContentContext(
                    query: snapshot.controls.applying(to: configuration.query),
                    search: snapshot.activeSearch,
                    visibleItemCount: snapshot.items.count,
                    collectionIDs: configuration.query.kind == .collection ? snapshot.items.map(\.id) : []
                )
            )
            #if os(tvOS)
                .focused($tvGridFocus, equals: .playback)
            #endif
            .padding(.horizontal, horizontalContentPadding)

            if presentation == .screen {
                HStack(spacing: PrismediaSpacing.small) {
                    if compactLibrary, let kind = configuration.query.kind ?? configuration.query.kinds.first {
                        Image(systemName: kind.thumbnailFallbackSystemImage)
                            .font(.headline)
                            .foregroundStyle(PrismediaColor.entityAccent(for: kind))
                            .accessibilityHidden(true)
                    }
                    Text(itemCountLabel)
                        .font(compactLibrary ? PrismediaTypography.metadata.weight(.medium) : .footnote.weight(.medium))
                        .foregroundStyle(compactLibrary ? PrismediaColor.textSecondary : PrismediaColor.textMuted)
                        .accessibilityIdentifier("entity.grid.count")

                    Spacer(minLength: 0)

                    if showsSortByCount && !selection.isActive {
                        sortMenu
                    }
                    if !compactLibrary {
                        newCollectionButton
                    }
                }
                .padding(.horizontal, horizontalContentPadding)

                if compactLibrary {
                    newCollectionButton
                        .padding(.horizontal, horizontalContentPadding)
                }
            }

            laidOutGridItems

            paginationFooter
                .padding(.horizontal, horizontalContentPadding)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var laidOutGridItems: some View {
        if usesFullBleedMediaFeed {
            gridItems
        } else {
            gridItems
                .padding(.horizontal, horizontalContentPadding)
        }
    }

    @ViewBuilder
    private var gridItems: some View {
        if displayMode == .feed,
            let feedMediaDependencies,
            let onOpenFeedItem
        {
            EntityMediaFeedView(
                items: snapshot.items,
                mediaSequence: service.mediaSequence(
                    for: snapshot, configuration: configuration,
                    pageSize: pageSize
                ),
                dependencies: feedMediaDependencies,
                selection: selection,
                onToggleSelection: toggleSelection,
                onOpen: onOpenFeedItem,
                onItemAppear: itemDidAppear
            )
        } else {
            EntityThumbnailGrid(
                items: snapshot.items,
                mediaSequence: service.mediaSequence(
                    for: snapshot, configuration: configuration,
                    pageSize: pageSize
                ),
                minimumColumnWidth: configuration.minimumColumnWidth,
                displayMode: displayMode,
                density: density
            ) { item, layout in
                EntityGridSelectionSurface(
                    item: item,
                    isSelectionActive: selection.isActive,
                    isSelected: selection.selectedIDs.contains(item.id),
                    onToggle: { toggleSelection(item.id) },
                    collectionOptions: collectionMenuOptions,
                    collectionOptionsAreLoading: collectionMenuOptionsAreLoading,
                    collectionOptionsLoadFailed: collectionMenuOptionsLoadFailed,
                    onAddToCollection: addToCollectionAction(for: item),
                    onReloadCollectionOptions: reloadCollectionMenuOptions
                ) {
                    itemContent(item, layout)
                }
                .environment(\.entityThumbnailShowsText, showsThumbnailText)
                .environment(\.usesLibraryGridCaption, compactLibrary && displayMode == .grid)
                #if os(tvOS)
                    .focused($tvGridFocus, equals: .item(item.id))
                    .prefersDefaultFocus(
                        prefersInitialTVFocus && item.id == snapshot.items.first?.id,
                        in: tvGridFocusNamespace
                    )
                #endif
                .onAppear { itemDidAppear(item.id) }
            }
        }
    }

    private var usesFullBleedMediaFeed: Bool {
        displayMode == .feed && feedMediaDependencies != nil && onOpenFeedItem != nil
    }

    private func itemDidAppear(_ itemID: UUID) {
        prewarmArtwork(after: itemID)
        guard itemID == snapshot.items.last?.id else { return }
        Task { await loadNextPage() }
    }

    #if os(tvOS)
        private func moveFromTVGridHeader(_ direction: MoveCommandDirection) {
            switch direction {
            case .down:
                guard let firstID = snapshot.items.first?.id else { return }
                tvGridFocus = hasTVPlaybackActions ? .playback : .item(firstID)
            case .up:
                tabFocusCoordinator.requestFocus()
            default:
                break
            }
        }

        private var hasTVPlaybackActions: Bool {
            configuration.query.kind.map(TVPlaybackCatalogPolicy.musicKinds.contains) == true
                && TopContent.self != EmptyView.self
        }
    #endif

    @ViewBuilder
    private var paginationFooter: some View {
        if snapshot.isLoadingNextPage {
            ProgressView("Loading more…")
                .frame(maxWidth: .infinity)
                .padding(.vertical, PrismediaSpacing.large)
        } else if let message = snapshot.paginationErrorMessage {
            VStack(spacing: PrismediaSpacing.medium) {
                Text(message)
                    .font(.callout)
                    .foregroundStyle(.secondary)

                PrismediaButton("Try Again") {
                    Task { await loadNextPage() }
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, PrismediaSpacing.medium)
        }
    }

    private var itemCountLabel: String {
        "\(snapshot.totalCount) item\(snapshot.totalCount == 1 ? "" : "s")"
    }

    @ViewBuilder
    private var selectionToggleButton: some View {
        EntityGridSelectionToggle(
            isActive: selection.isActive,
            isDisabled: actionInFlight != nil
        ) {
            if selection.isActive {
                exitSelection()
            } else {
                selection.enter()
            }
        }
    }

    /// Content-layer New Collection action, beside the item count or in the empty state, so it does not
    /// crowd the compact navigation title. Hidden while selecting and on tvOS.
    @ViewBuilder
    private var newCollectionButton: some View {
        #if os(iOS) || os(macOS)
            if actionPolicy.offersCollectionCreation, !selection.isActive {
                PrismediaButton("New Collection", systemImage: "plus") {
                    newCollectionSheetPresented = true
                }
                .controlSize(.small)
                .accessibilityIdentifier("entity.grid.new-collection")
            }
        #endif
    }

    private var trailingToolbarPlacement: ToolbarItemPlacement {
        #if os(iOS)
            .topBarTrailing
        #else
            .primaryAction
        #endif
    }

    private var sortMenu: some View {
        EntityGridSortMenu(
            catalog: controlCatalog,
            controls: snapshot.controls,
            onSelect: selectSort,
            onReshuffle: requestReshuffle,
            onReverseDirection: reverseSortDirection,
            showsCurrentSort: showsSortByCount
        )
    }

    private var filterButton: some View {
        EntityGridFilterButton(
            activeFilterCount: snapshot.controls.filters.activeCount
        ) {
            filtersPresented = true
        }
    }

    private var displayMenu: some View {
        EntityGridDisplayMenu(
            availableDisplayModes: configuration.availableDisplayModes,
            displayMode: displayMode,
            density: density,
            pageSize: pageSize,
            appDefaultShowsThumbnailText: environment.entityThumbnailShowsText,
            showsThumbnailTextOverride: showsThumbnailTextOverride,
            presets: presets,
            preferencesAreDefault: preferencesAreDefault,
            onSelectDisplayMode: selectDisplayMode,
            onSelectDensity: selectDensity,
            onSelectPageSize: selectPageSize,
            onSetShowsThumbnailText: setShowsThumbnailText,
            onApplyPreset: requestApplyPreset,
            onRequestSavePreset: presentSavePreset,
            onDeletePreset: deletePreset,
            onResetPreferences: requestResetPreferences,
            compactLibrary: compactLibrary
        )
    }

    private var showsThumbnailText: Bool {
        showsThumbnailTextOverride ?? environment.entityThumbnailShowsText
    }

    private func selectSort(_ sort: EntityGridSort) {
        var controls = snapshot.controls
        controls.sort = sort
        if sort == .random {
            controls.randomSeed = EntityGridControls.nextRandomSeed()
        }
        Task { await applyControls(controls) }
    }

    private func reverseSortDirection() {
        var controls = snapshot.controls
        controls.sortDescending.toggle()
        Task { await applyControls(controls) }
    }

    private func selectDisplayMode(_ mode: EntityGridDisplayMode) {
        guard configuration.availableDisplayModes.contains(mode), displayMode != mode else { return }
        displayMode = mode
        savePreferences()
    }

    private func selectDensity(_ newDensity: EntityGridDensity) {
        guard density != newDensity else { return }
        density = newDensity
        savePreferences()
    }

    private func selectPageSize(_ newPageSize: Int) {
        guard pageSize != newPageSize else { return }
        pageSize = newPageSize
        savePreferences()
        Task { await loadFirstPage(preservingContent: false) }
    }

    private func setShowsThumbnailText(_ showsText: Bool?) {
        guard showsThumbnailTextOverride != showsText else { return }
        showsThumbnailTextOverride = showsText
        savePreferences()
    }

    private func requestApplyPreset(_ preset: EntityGridPreset) {
        Task { await applyPreset(preset) }
    }

    private func applyPreset(_ preset: EntityGridPreset) async {
        let preferences = preset.preferences
        snapshot.setControls(preferences.controls(baselineQuery: configuration.query))
        displayMode = configuration.resolvedDisplayMode(restoring: preferences.displayMode)
        density = preferences.density
        pageSize = preferences.pageSize ?? configuration.pageSize
        showsThumbnailTextOverride = preferences.showsThumbnailTextOverride
        savePreferences()
        await loadFirstPage(preservingContent: false)
    }

    private func presentSavePreset() {
        presetName = ""
        savePresetPresented = true
    }

    private func savePreset() {
        preferencesStore.savePreset(
            named: presetName,
            preferences: currentPreferences,
            for: configuration.preferencesID
        )
        presetName = ""
        presets = preferencesStore.loadPresets(for: configuration.preferencesID)
    }

    private func deletePreset(_ preset: EntityGridPreset) {
        preferencesStore.deletePreset(id: preset.id, for: configuration.preferencesID)
        presets = preferencesStore.loadPresets(for: configuration.preferencesID)
    }

    private var emptyDescription: String {
        guard let activeSearch = snapshot.activeSearch else {
            #if os(tvOS)
                return "Nothing is ready to play here yet. Manage your library on another device."
            #else
            return configuration.emptyDescription
            #endif
        }
        return "No items match “\(activeSearch)”."
    }

    private func loadIfNeeded() async {
        guard snapshot.state == .idle || snapshot.state == .loading else { return }
        await loadFirstPage(preservingContent: false)
    }

    private func refresh() async {
        let clock = ContinuousClock()
        let startedAt = clock.now
        let wasRandom = snapshot.controls.sort == .random
        let request = snapshot.beginRefresh(
            configuration: configuration,
            pageSize: pageSize
        )
        if wasRandom { savePreferences() }
        await loadFirstPage(request)

        let elapsed = startedAt.duration(to: clock.now)
        guard let remaining = EntityGridRefreshIndicatorPolicy.remainingDuration(after: elapsed)
        else { return }
        try? await Task.sleep(for: remaining)
    }

    private func submitSearch() async {
        snapshot.setSearch(searchText)
        await loadFirstPage(preservingContent: false)
    }

    private func searchIfChanged() async {
        guard snapshot.setSearch(searchText) else { return }
        await loadFirstPage(preservingContent: false)
    }

    private func applyControls(_ controls: EntityGridControls) async {
        snapshot.setControls(controls)
        savePreferences()
        await loadFirstPage(preservingContent: false)
    }

    private func resetPreferences() async {
        snapshot.resetControls(for: configuration)
        displayMode = configuration.defaultDisplayMode
        density = .standard
        pageSize = configuration.pageSize
        showsThumbnailTextOverride = nil
        preferencesStore.reset(for: configuration.preferencesID)
        await loadFirstPage(preservingContent: false)
    }

    private func requestResetPreferences() {
        Task { await resetPreferences() }
    }

    private func savePreferences() {
        preferencesStore.save(currentPreferences, for: configuration.preferencesID)
    }

    private var currentPreferences: EntityGridPreferences {
        EntityGridPreferences(
            controls: snapshot.controls,
            displayMode: displayMode,
            density: density,
            pageSize: pageSize,
            showsThumbnailText: showsThumbnailTextOverride
        )
    }

    private var preferencesAreDefault: Bool {
        currentPreferences
            == EntityGridPreferences(
                controls: configuration.defaultControls(),
                displayMode: configuration.defaultDisplayMode,
                pageSize: configuration.pageSize
            )
    }

    private func reshuffle() async {
        guard snapshot.reshuffle() else { return }
        savePreferences()
        await loadFirstPage(preservingContent: false)
    }

    private func requestReshuffle() {
        Task { await reshuffle() }
    }

    private func loadFirstPage(preservingContent: Bool) async {
        let request = snapshot.beginFirstPage(
            configuration: configuration,
            pageSize: pageSize,
            preservingContent: preservingContent
        )

        await loadFirstPage(request)
    }

    private func loadFirstPage(_ request: EntityGridPageRequest) async {
        do {
            let page = try await service.loadFirstPage(request)
            guard !Task.isCancelled else {
                snapshot.cancel(request)
                return
            }
            if snapshot.receiveFirstPage(page, for: request) {
                selection.reconcile(withAvailableIDs: Set(snapshot.items.map(\.id)))
            }
        } catch is CancellationError {
            snapshot.cancel(request)
        } catch {
            guard !Task.isCancelled else {
                snapshot.cancel(request)
                return
            }
            snapshot.failFirstPage(title: configuration.title, for: request)
        }
    }

    private func loadNextPage() async {
        guard
            let request = snapshot.beginNextPage(
                configuration: configuration,
                pageSize: pageSize
            )
        else { return }

        do {
            let page = try await service.loadNextVisiblePage(request)
            guard !Task.isCancelled else {
                snapshot.cancel(request)
                return
            }
            snapshot.receiveNextPage(page, for: request)
        } catch is CancellationError {
            snapshot.cancel(request)
        } catch {
            guard !Task.isCancelled else {
                snapshot.cancel(request)
                return
            }
            snapshot.failNextPage(for: request)
        }
    }

    private func prewarmArtwork(after itemID: UUID) {
        guard let client = environment.client else { return }
        let batchSize = 8
        guard
            EntityGridArtworkPrewarming.shouldStartBatch(
                after: itemID,
                in: snapshot.items,
                batchSize: batchSize
            )
        else { return }
        let candidates = EntityGridArtworkPrewarming.items(
            after: itemID,
            in: snapshot.items,
            limit: batchSize
        )
        let urls = candidates.compactMap { client.assetURL(for: $0.bestCoverPath) }
        guard !urls.isEmpty else { return }

        let artworkLoader = environment.artworkLoader
        Task(priority: .utility) {
            await artworkLoader.prewarm(urls)
        }
    }

    private func errorBanner(_ message: String) -> some View {
        HStack(spacing: PrismediaSpacing.medium) {
            Text(message)
                .font(.callout)
                .foregroundStyle(PrismediaColor.destructive)

            Spacer(minLength: PrismediaSpacing.small)

            PrismediaButton("Try Again") {
                Task { await refresh() }
            }
        }
        .padding(PrismediaSpacing.extraLarge)
        .frame(maxWidth: .infinity, alignment: .leading)
        .prismediaPanel()
    }

    private var selectedItems: [EntityThumbnail] {
        snapshot.items.filter { selection.selectedIDs.contains($0.id) }
    }

    #if os(iOS) || os(macOS)
        /// Custom-only selection flows such as Identify have no library mutation service.
        private var gridEditor: BulkEditSession? {
            mutationService == nil ? nil : bulkEdit
        }

        private var bulkEditTargets: [EntityThumbnail] {
            guard let gridEditor, !gridEditor.interrupted else { return [] }
            return selectedItems.filter { BulkEditSession.supports($0) }
        }

        private func editSelected() {
            guard actionInFlight == nil, let gridEditor else { return }
            let targets = bulkEditTargets
            guard !targets.isEmpty else { return }
            gridEditor.open(targets)
        }

        private var reviewBulkEdit: (() -> Void)? {
            guard let gridEditor, gridEditor.interrupted || gridEditor.hasHistory else { return nil }
            return {
                guard actionInFlight == nil else { return }
                gridEditor.reopen()
            }
        }
    #endif

    private var selectedCollectionReferences: [CollectionEntityReference] {
        actionPolicy.collectionReferences(in: selectedItems)
    }

    private var availableBuiltInActions: Set<EntityGridBuiltInAction> {
        guard mutationService != nil else { return [] }
        return actionPolicy.availableBuiltInActions(for: selectedItems)
    }

    private var availableCustomActions: [EntityGridCustomAction] {
        actionPolicy.availableCustomActions(for: selectedItems)
    }

    private var actionConfirmationPresented: Binding<Bool> {
        Binding(
            get: { actionConfirmation != nil },
            set: { if !$0 { actionConfirmation = nil } }
        )
    }

    private var mutationFailurePresented: Binding<Bool> {
        Binding(
            get: { mutationFailureAlertPresented },
            set: { mutationFailureAlertPresented = $0 }
        )
    }

    private var mutationFailureMessage: String {
        let count = mutationFailures.count
        let details = mutationFailures.prefix(4)
            .map { "\($0.title): \($0.message)" }
            .joined(separator: "\n")
        let summary =
            selection.isActive
            ? "remain selected so you can retry"
            : "could not be updated"
        return "\(count) item\(count == 1 ? "" : "s") \(summary).\n\(details)"
    }

    private func toggleSelection(_ entityID: UUID) {
        selection.toggle(entityID)
    }

    private func selectAllVisible() {
        selection.selectAllVisible(snapshot.items.map(\.id))
    }

    private func clearSelection() {
        selection.clear()
        mutationFailures.removeAll()
    }

    private func exitSelection() {
        selection.exit()
        mutationFailures.removeAll()
    }

    private func requestAction(_ action: EntityGridSelectionAction) {
        guard actionInFlight == nil, !selectedItems.isEmpty else { return }
        switch action {
        case .addToCollection:
            #if os(iOS) || os(macOS)
                presentCollectionSheet(with: selectedCollectionReferences)
            #endif
        case .markNsfw(let value):
            actionConfirmation = EntityGridActionConfirmation(
                action: action,
                title: value ? "Mark Selected Items NSFW?" : "Mark Selected Items SFW?",
                message:
                    "This updates the safety classification for \(selectedItems.count) selected item\(selectedItems.count == 1 ? "" : "s").",
                isDestructive: false
            )
        case .removeWanted:
            actionConfirmation = EntityGridActionConfirmation(
                action: action,
                title: "Remove Selected Wanted Items?",
                message:
                    "This stops acquisition work, removes fileless placeholders, and keeps them out of automatic discovery until they are explicitly requested again.",
                isDestructive: true
            )
        case .custom(let id):
            guard let custom = actionPolicy.customActions.first(where: { $0.id == id }) else { return }
            if let title = custom.confirmationTitle {
                actionConfirmation = EntityGridActionConfirmation(
                    action: action,
                    title: title,
                    message: custom.confirmationMessage ?? "Apply this action to the selected items?",
                    isDestructive: custom.isDestructive
                )
            } else {
                Task { await perform(action) }
            }
        }
    }

    private func perform(_ action: EntityGridSelectionAction) async {
        guard actionInFlight == nil else { return }
        let targets = selectedItems
        guard !targets.isEmpty else { return }
        actionConfirmation = nil
        actionInFlight = action
        let result: EntityGridMutationResult
        switch action {
        case .addToCollection:
            actionInFlight = nil
            return
        case .markNsfw(let value):
            result = await actionService?.markNsfw(value, items: targets) ?? unavailableResult(targets)
        case .removeWanted:
            result = await actionService?.removeWanted(items: targets) ?? unavailableResult(targets)
        case .custom(let id):
            guard let custom = actionPolicy.customActions.first(where: { $0.id == id }) else {
                actionInFlight = nil
                return
            }
            result = await custom.perform(with: targets)
        }
        actionInFlight = nil
        receiveMutationResult(result)
    }

    private var actionService: EntityGridActionService? {
        mutationService.map(EntityGridActionService.init(mutations:))
    }

    private func receiveMutationResult(_ result: EntityGridMutationResult) {
        selection.remove(result.succeededIDs)
        mutationFailures = result.failures
        mutationFailureAlertPresented = !result.failures.isEmpty
        if !result.succeededIDs.isEmpty {
            environment.entityDidMutate()
        }
    }

    private func addToCollectionAction(
        for item: EntityThumbnail
    ) -> ((EntityThumbnail) -> Void)? {
        guard
            mutationService != nil,
            !actionPolicy.collectionReferences(in: [item]).isEmpty
        else { return nil }

        return { collection in
            #if os(tvOS)
                Task {
                    await add(item, to: collection)
                }
            #else
                presentCollectionSheet(
                    with: actionPolicy.collectionReferences(in: [item])
                )
            #endif
        }
    }

    #if os(iOS) || os(macOS)
        private func presentCollectionSheet(with references: [CollectionEntityReference]) {
            guard !references.isEmpty else { return }
            collectionSheetReferences = references
            collectionSheetPresented = true
        }

        /// Refreshes Collection lists and opens the new Collection while its creation sheet is still up,
        /// so the sheet slides away to reveal the Collection rather than this grid.
        private func openCreatedCollection(_ collection: EntityThumbnail) {
            environment.entityDidMutate()
            router.open(entity: collection)
        }
    #endif

    private var collectionMenuOptions: [EntityThumbnail] {
        #if os(tvOS)
            tvCollectionOptions
        #else
            []
        #endif
    }

    private var collectionMenuOptionsAreLoading: Bool {
        #if os(tvOS)
            tvCollectionOptionsAreLoading
        #else
            false
        #endif
    }

    private var collectionMenuOptionsLoadFailed: Bool {
        #if os(tvOS)
            tvCollectionOptionsLoadFailed
        #else
            false
        #endif
    }

    private var reloadCollectionMenuOptions: (() -> Void)? {
        #if os(tvOS)
            reloadTVCollectionOptions
        #else
            nil
        #endif
    }

    #if os(tvOS)
        private var defaultTVGridFocus: TVGridFocus? {
            guard prefersInitialTVFocus else { return nil }
            if let lastFocusedItemID,
                snapshot.items.contains(where: { $0.id == lastFocusedItemID })
            {
                return .item(lastFocusedItemID)
            }
            return snapshot.items.first.map { .item($0.id) }
        }

        private func restoreTVGridFocusIfNeeded() {
            guard let target = defaultTVGridFocus else { return }
            Task { @MainActor in
                await Task.yield()
                tvGridFocus = target
                resetFocus(in: tvGridFocusNamespace)
            }
        }

        private func loadTVCollectionOptionsIfNeeded() async {
            guard tvCollectionOptions.isEmpty, !tvCollectionOptionsAreLoading else { return }
            await loadTVCollectionOptions()
        }

        private func reloadTVCollectionOptions() {
            Task { await loadTVCollectionOptions() }
        }

        private func loadTVCollectionOptions() async {
            guard let mutationService else { return }
            tvCollectionOptionsAreLoading = true
            tvCollectionOptionsLoadFailed = false
            defer { tvCollectionOptionsAreLoading = false }
            do {
                tvCollectionOptions = try await mutationService.loadCollectionOptions().sorted {
                    $0.title.localizedStandardCompare($1.title) == .orderedAscending
                }
            } catch is CancellationError {
                return
            } catch {
                tvCollectionOptionsLoadFailed = true
            }
        }

        private func add(
            _ item: EntityThumbnail,
            to collection: EntityThumbnail
        ) async {
            let result =
                await actionService?.addToCollection(
                    collection.id,
                    items: [item]
                ) ?? unavailableResult([item])
            receiveMutationResult(result)
        }
    #endif

    private func unavailableResult(
        _ items: [EntityThumbnail]
    ) -> EntityGridMutationResult {
        EntityGridMutationResult(
            failures: items.map {
                EntityGridMutationFailure(
                    entityID: $0.id,
                    title: $0.title,
                    message: "The server mutation service is unavailable."
                )
            }
        )
    }

}

/// The shared, presentational entity grid used by both library pages and
/// child collections embedded in an entity detail page.

extension EntityGridView where TopContent == EmptyView {
    public init(
        configuration: EntityGridConfiguration,
        loader: any EntityGridLoading,
        presentation: EntityGridPresentation = .screen,
        preferencesStore: EntityGridPreferencesStore = .standard,
        horizontalContentPadding: CGFloat? = nil,
        feedMediaDependencies: EntityMediaFeedDependencies? = nil,
        onOpenFeedItem: ((EntityThumbnail, EntityMediaSequence) -> Void)? = nil,
        automaticRefreshInterval: Duration? = nil,
        startsInSelectionMode: Bool = false,
        actionPolicy: EntityGridActionPolicy = .disabled,
        mutationService: (any EntityGridMutationServicing)? = nil,
        prefersInitialTVFocus: Bool = false,
        showsPaper: Bool = true,
        @ViewBuilder itemContent: @escaping (EntityThumbnail, EntityThumbnailLayout) -> ItemContent
    ) {
        self.init(
            configuration: configuration,
            loader: loader,
            presentation: presentation,
            preferencesStore: preferencesStore,
            horizontalContentPadding: horizontalContentPadding,
            feedMediaDependencies: feedMediaDependencies,
            onOpenFeedItem: onOpenFeedItem,
            automaticRefreshInterval: automaticRefreshInterval,
            startsInSelectionMode: startsInSelectionMode,
            actionPolicy: actionPolicy,
            mutationService: mutationService,
            prefersInitialTVFocus: prefersInitialTVFocus,
            showsPaper: showsPaper,
            topContent: { _ in EmptyView() },
            itemContent: itemContent
        )
    }
}

extension EntityGridView where TopContent == EmptyView, ItemContent == EntityThumbnailCardView {
    public init(
        configuration: EntityGridConfiguration,
        loader: any EntityGridLoading,
        preferencesStore: EntityGridPreferencesStore = .standard,
        automaticRefreshInterval: Duration? = nil,
        startsInSelectionMode: Bool = false,
        actionPolicy: EntityGridActionPolicy = .disabled,
        mutationService: (any EntityGridMutationServicing)? = nil
    ) {
        self.init(
            configuration: configuration,
            loader: loader,
            preferencesStore: preferencesStore,
            automaticRefreshInterval: automaticRefreshInterval,
            startsInSelectionMode: startsInSelectionMode,
            actionPolicy: actionPolicy,
            mutationService: mutationService
        ) { item, layout in
            EntityThumbnailCardView(item: item, layout: layout)
        }
    }
}

#if DEBUG

    #Preview("Entity Grid · Content") {
        PreviewShell(signedIn: true) {
            NavigationStack {
                EntityGridView(
                    configuration: EntityGridConfiguration(
                        title: "Videos",
                        query: EntityListQuery(kind: .video),
                        supportsSearch: true
                    ),
                    loader: EntityGridPreviewLoader(
                        response: EntityListResponse(items: PrismediaPreviewData.videos)
                    ),
                    preferencesStore: .disabled
                )
            }
        }
        #if os(tvOS)
            .environment(TVTabFocusCoordinator())
        #endif
    }
#endif
