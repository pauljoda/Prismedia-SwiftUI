import SwiftUI

#if os(iOS) || os(macOS)
    struct IdentifyView: View {
        @Environment(\.prismediaPageIsActive) private var pageIsActive
        @Environment(\.scenePhase) private var scenePhase
        @State private var session: IdentifySession
        @State private var hasLoaded = false
        @State private var openingItem = false
        @Environment(MetadataSheetPresenter.self) private var presenter: MetadataSheetPresenter?
        @State private var localReview = false

        private var showsReview: Bool { localReview || presenter?.session != nil }

        private func presentReview() {
            if let presenter {
                presenter.session = session
            } else {
                localReview = true
            }
        }

        private let automaticallyLoads: Bool

        init(session: IdentifySession, automaticallyLoads: Bool = true) {
            _session = State(initialValue: session)
            self.automaticallyLoads = automaticallyLoads
        }

        var body: some View {
            @Bindable var session = session
            NavigationStack {
                IdentifyDashboardView(
                    session: session,
                    onOpenKind: openKind,
                    onReviewItem: review,
                    onReviewAll: reviewAll
                )
                .disabled(openingItem)
                .overlay { if openingItem { ProgressView() } }
                .navigationTitle("Identify")
                #if os(iOS)
                    .navigationBarTitleDisplayMode(.inline)
                #endif
                .navigationDestination(item: $session.selectedKind) { kind in
                    IdentifyKindBrowseView(session: session, kind: kind)
                }
            }
            .prismediaScreenBackground()
            .task(id: liveRefreshIsActive) {
                guard automaticallyLoads, liveRefreshIsActive else {
                    session.cancelPolling()
                    return
                }
                // A replacement dashboard joins the live review without reseeding its choices.
                if let active = presenter?.session {
                    self.session = active
                    hasLoaded = true
                    return
                }
                if hasLoaded {
                    await session.refreshQueue()
                } else {
                    await session.load()
                    guard !Task.isCancelled else { return }
                    hasLoaded = true
                }
            }
            .task(id: liveRefreshIsActive && !showsReview) {
                guard automaticallyLoads, liveRefreshIsActive, !showsReview else { return }
                while !Task.isCancelled {
                    do { try await Task.sleep(for: .seconds(10)) } catch { return }
                    await session.refreshQueue()
                }
            }
            .onReceive(
                NotificationCenter.default.publisher(
                    for: AdministrativeProviderCatalogEvent.didChange
                )
            ) { _ in
                Task { await session.refreshProviders() }
            }
            .onDisappear { if !showsReview { session.cancelPolling() } }
            .sheet(isPresented: $localReview) { IdentifyReviewSheet(session: session) }
            .alert(
                "Identify Unavailable",
                isPresented: Binding(
                    get: { session.errorMessage != nil },
                    set: { if !$0 { session.errorMessage = nil } }
                )
            ) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(session.errorMessage ?? "Unknown error")
            }
            .accessibilityIdentifier("identify.root")
        }

        private var liveRefreshIsActive: Bool {
            pageIsActive && scenePhase == .active
        }

        private func openKind(_ kind: EntityKind) {
            session.prepareBrowse(kind: kind)
        }

        private func review(_ item: AdministrativeIdentifyQueueItem) {
            guard !openingItem else { return }
            openingItem = true
            Task {
                defer { openingItem = false }
                await session.open(entityID: item.entityID)
                if session.errorMessage == nil, session.selectedItemID == item.entityID { presentReview() }
            }
        }

        private func reviewAll() {
            session.reviewAll()
            if session.selectedItem != nil { presentReview() }
        }
    }

    #if DEBUG
        #Preview("Identify · Compact") {
            IdentifyView(
                session: .init(
                    service: AdministrativePreviewService(),
                    browser: IdentifyPreviewEntityBrowser(),
                    initialQueue: [
                        IdentifyPreviewFixtures.reviewItem,
                        IdentifyPreviewFixtures.errorItem,
                    ],
                    initialProviders: [IdentifyPreviewFixtures.provider]
                ),
                automaticallyLoads: false
            )
        }

        #Preview("Identify · Wide") {
            IdentifyView(
                session: .init(
                    service: AdministrativePreviewService(),
                    browser: IdentifyPreviewEntityBrowser(),
                    initialQueue: [
                        IdentifyPreviewFixtures.reviewItem,
                        IdentifyPreviewFixtures.errorItem,
                    ],
                    initialProviders: [IdentifyPreviewFixtures.provider]
                ),
                automaticallyLoads: false
            )
            .frame(width: 1_000, height: 720)
        }
    #endif
#endif
