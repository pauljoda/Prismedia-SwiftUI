import SwiftUI

#if os(tvOS)
    struct TVHomeView: View {
        @State private var snapshot = TVHomeSnapshot()
        @State private var failedShelfIDs = Set<String>()
        @State private var hasLoaded = false
        @State private var pinnedShelves: [TVHomePinnedShelf] = []
        @State private var pinLoadGeneration = 0

        private let useCase: TVHomeUseCase
        private let loadPins: @MainActor () async -> [TVHomePinnedShelf]
        private let onSelectTab: (String) -> Void

        init(client: PrismediaAPIClient, onSelectTab: @escaping (String) -> Void) {
            useCase = TVHomeUseCase(loader: PrismediaTVHomeLoader(client: client))
            let pins = SearchPinService(client: client)
            loadPins = { await pins.televisionShelves() }
            self.onSelectTab = onSelectTab
        }

        init(
            loader: any TVHomeLoading,
            pinnedShelves: [TVHomePinnedShelf] = [],
            onSelectTab: @escaping (String) -> Void
        ) {
            useCase = TVHomeUseCase(loader: loader)
            loadPins = { pinnedShelves }
            self.onSelectTab = onSelectTab
        }

        var body: some View {
            Group {
                if hasLoaded {
                    GeometryReader { viewport in
                        ScrollView {
                            LazyVStack(alignment: .leading, spacing: 48) {
                                TVHomeHero(
                                    items: snapshot.heroItems,
                                    viewportHeight: viewport.size.height
                                )

                                ForEach(TVAppCatalog.homeShelves) { shelf in
                                    TVHomeShelfSection(
                                        shelf: shelf,
                                        items: snapshot.items(for: shelf.id),
                                        failed: failedShelfIDs.contains(shelf.id),
                                        onReload: { Task { await load() } },
                                        onSelectTab: onSelectTab
                                    )
                                    if shelf.query.status == PrismediaContractCodes.EntityListStatus.inProgress {
                                        ForEach(pinnedShelves) { pin in
                                            TVHomeShelfSection(pin: pin)
                                        }
                                    }
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.bottom, 80)
                        }
                        .ignoresSafeArea(edges: .top)
                    }
                } else {
                    PrismediaLoadingView("Loading TV home…")
                }
            }
            .prismediaScreenBackground()
            .task { await loadIfNeeded() }
            .task { await refreshPins() }
            .refreshable {
                await PrismediaRefreshAction.perform {
                    await load()
                    await refreshPins()
                }
            }
            .accessibilityIdentifier("tv.home")
        }

        // Refresh on return without replacing the hero or resetting remote focus on the other shelves.
        private func refreshPins() async {
            pinLoadGeneration += 1
            let generation = pinLoadGeneration
            let shelves = await loadPins()
            guard !Task.isCancelled, generation == pinLoadGeneration else { return }
            pinnedShelves = shelves
        }

        private func loadIfNeeded() async {
            guard !hasLoaded else { return }
            await load()
        }

        private func load() async {
            failedShelfIDs = []
            let result = await useCase.load()
            guard !Task.isCancelled else { return }
            snapshot = result.snapshot
            failedShelfIDs = result.failedShelfIDs
            hasLoaded = true
        }
    }

    #if DEBUG

        #Preview("TV Home") {
            @Previewable @State var tabFocusCoordinator = TVTabFocusCoordinator()
            PreviewShell {
                NavigationStack {
                    TVHomeView(
                        loader: TVHomePreviewLoader(),
                        pinnedShelves: [
                            TVHomePinnedShelf(
                                id: UUID(uuidString: "8132DA8D-FFD2-447F-8EDC-BDD23DF1A855")!,
                                title: "Movie night",
                                items: [TVHomePreviewLoader().item, PrismediaPreviewData.series]
                            )
                        ],
                        onSelectTab: { _ in }
                    )
                }
            }
            .environment(tabFocusCoordinator)
        }
    #endif
#endif
