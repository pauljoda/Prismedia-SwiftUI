#if os(iOS)
    import SwiftUI

    /// Administrator-only checks. Refreshing never submits work to the server.
    struct AttentionView: View {
        @Environment(PrismediaAppEnvironment.self) private var environment
        @Environment(PrismediaAppRouter.self) private var router
        @Environment(\.prismediaPageIsActive) private var active
        @State private var report: AttentionReport?
        @State private var previews: [EntityThumbnail] = []
        @State private var checking = false
        @State private var requestID = UUID()

        let client: PrismediaAPIClient
        let userID: UUID
        let retries: AttentionScanSession
        let present: (AttentionPresentation) -> Void
        let willNavigate: () -> Void

        private var request: AttentionRequest {
            AttentionRequest(revision: environment.contentRevision, excluded: PhotoTrash.of(userID).photoIDs,
                             active: active)
        }

        var body: some View {
            Group {
                if let report {
                    AttentionOverview(
                        report: report, previews: previews, retries: retries, open: open,
                        retry: { issue in Task { await retries.retry(issue, using: client) } },
                        refresh: refresh
                    )
                } else {
                    PrismediaLoadingView("Checking the library…")
                }
            }
            .prismediaScreenBackground()
            .navigationTitle("Needs Attention")
            .navigationSubtitle(subtitle)
            .toolbar {
                ToolbarItemGroup(placement: .primaryAction) {
                    PrismediaToolbarActionButton("Libraries", systemImage: "folder.badge.gearshape") {
                        open(.library(nil))
                    }
                    PrismediaToolbarActionButton("Refresh checks", systemImage: "arrow.clockwise", action: refresh)
                        .disabled(checking || retries.isRequesting)
                }
            }
            .task(id: request) {
                if active { await load() }
            }
            .refreshable {
                guard !checking, !retries.isRequesting else { return }
                await load(clearFinished: true)
            }
        }

        private var subtitle: String {
            guard let report, !checking else { return String(localized: "Checking…") }
            return String(localized: "Checked \(report.checked.formatted(date: .omitted, time: .shortened))")
        }

        private func refresh() {
            guard !checking, !retries.isRequesting else { return }
            Task { await load(clearFinished: true) }
        }

        private func load(clearFinished: Bool = false) async {
            let id = UUID()
            requestID = id
            checking = true
            defer { if id == requestID { checking = false } }
            let excluded = request.excluded
            async let storage = try? client.attentionStorage()
            async let work = try? client.attentionWork()
            async let unorganized = try? client.attentionUnorganizedCount()
            async let photos = try? PhotosService(client: client).reviewCounts(excluding: excluded)
            let result = await AttentionReport(issues: storage, work: work, unorganized: unorganized, photos: photos)
            guard id == requestID, !Task.isCancelled else { return }
            if clearFinished, result.issues != nil { retries.clearFinished() }
            report = result
            previews = []
            checking = false

            // Match artwork is optional. A failed thumbnail request never hides a review.
            guard let work = result.work else { return }
            let ids = work.matches.previewIds + work.identifyErrors.previewIds
            guard !ids.isEmpty, let items = try? await client.fetchEntityThumbnails(ids: ids),
                  id == requestID, !Task.isCancelled else { return }
            previews = items
        }

        private func open(_ action: AttentionAction) {
            willNavigate()
            switch action {
            case .library(let id):
                let fragment = id.map { "#library-\($0.uuidString.lowercased())" } ?? ""
                present(.admin(title: String(localized: "Libraries"), path: "/settings/libraries?nativeContent" + fragment))
            case .jobs:
                present(.admin(title: String(localized: "Jobs"), path: "/jobs?nativeContent"))
            case .identify(let id):
                if let id {
                    let session = IdentifySession(
                        service: AdministrationService(client: client),
                        browser: PrismediaIdentifyEntityBrowser(client: client),
                        hidesNsfw: !client.allowsNsfwContent
                    )
                    present(.identify(.init(entityID: id, session: session)))
                } else {
                    let mode = ModeCatalog.manage
                    guard let destination = mode.destination(id: ManageDestination.identify.rawValue) else { return }
                    router.select(mode: mode, destination: destination)
                }
            case .download(let id):
                let query = id.map { "&acquisitionId=\($0.uuidString.lowercased())" } ?? ""
                present(.admin(title: String(localized: "Downloads"), path: "/downloads?nativeContent" + query))
            case .unorganized:
                router.openSearch(query: "", filters: SearchHubFilterState(hasFile: true, organized: false))
            case .photos(let list):
                let mode = ModeCatalog.photosForAdministrators
                guard let review = mode.destination(id: PhotosDestination.review.rawValue) else { return }
                router.setPagePath(NavigationPath(), for: review.id)
                router.select(mode: mode, destination: review)
                router.open(page: PhotosRoute.reviewPage(.list(list)))
            }
        }
    }
#endif
