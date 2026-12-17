import SwiftUI

#if os(iOS) || os(macOS)
    public struct RequestFeatureView: View {
        private let service: any RequestFeatureServicing
        private let hidesNsfw: Bool
        private let onNavigateToEntity: (RequestEntityNavigationIntent) -> Void

        @Binding private var kind: RequestKindDefinition?
        @State private var reviewRoute: RequestReviewRoute?
        @Environment(RequestWorkspaceSession.self) private var workspace: RequestWorkspaceSession?
        @State private var localSession = RequestWorkspaceSession()
        @State private var isLoadingProviders = false
        private var state: RequestWorkspaceSession { workspace ?? localSession }

        private static let searchPageSize = PluginSearchPagingPolicy.pageSize
        private static let searchMaxLimit = PluginSearchPagingPolicy.maximumLimit

        public init(
            service: any AdministrationServicing,
            kind: Binding<RequestKindDefinition?> = .constant(nil),
            hidesNsfw: Bool = true,
            onNavigateToEntity: @escaping (RequestEntityNavigationIntent) -> Void = { _ in }
        ) {
            self.service = AdministrationRequestFeatureService(administration: service)
            _kind = kind
            self.hidesNsfw = hidesNsfw
            self.onNavigateToEntity = onNavigateToEntity
        }

        init(
            requestService: any RequestFeatureServicing,
            kind: Binding<RequestKindDefinition?> = .constant(nil),
            hidesNsfw: Bool = true,
            onNavigateToEntity: @escaping (RequestEntityNavigationIntent) -> Void = { _ in }
        ) {
            service = requestService
            _kind = kind
            self.hidesNsfw = hidesNsfw
            self.onNavigateToEntity = onNavigateToEntity
        }

        public var body: some View {
            Group {
                if isLoadingProviders, state.providers.isEmpty, !state.hasSearched {
                    PrismediaLoadingView("Loading request providers…")
                } else if let kind {
                    searchSurface(for: kind)
                } else {
                    #if os(iOS)
                        if state.errorMessage == nil {
                            RequestKindList(selection: $kind) { kind in
                                eligibleProviders(for: kind).map(\.name)
                            }
                        } else {
                            kindSelectionSurface
                        }
                    #else
                        kindSelectionSurface
                    #endif
                }
            }
            .task { await loadProviders() }
            .onReceive(NotificationCenter.default.publisher(for: AdministrativeProviderCatalogEvent.didChange)) { _ in
                Task { await loadProviders(force: true) }
            }
            .onChange(of: kind) { _, _ in resetForKindChange() }
            .sheet(
                item: $reviewRoute,
                onDismiss: finishReviewDismissal
            ) { route in
                RequestIdentifyFlowSheet(
                    mode: .request,
                    phase: state.flowPhase,
                    showsBackToSearch: true
                ) {
                    RequestReviewView(
                        service: service,
                        route: route,
                        hidesNsfw: hidesNsfw,
                        flowPhase: $localSession.flowPhase,
                        onNavigateToEntity: openEntityBehindReview
                    )
                }
            }
            .accessibilityIdentifier("request.feature")
        }

        private func searchSurface(
            for requestKind: RequestKindDefinition
        ) -> some View {
            @Bindable var draft = state
            let loadMoreAction: (() -> Void)? = canLoadMore ? { loadMore() } : nil
            return PluginSearchSurface(
                title: "Find a match",
                noProvidersMessage: noProviderMessage(for: requestKind),
                entityKind: requestKind.pluginEntityKind,
                providers: eligibleProviders(for: requestKind),
                selectedProviderID: $draft.selectedProviderID,
                values: $draft.fieldValues,
                candidates: candidates,
                hasSearched: state.hasSearched,
                isSearching: state.isSearching,
                errorMessage: state.errorMessage,
                searchStatus: searchStatus,
                notices: state.providerWarnings.map { "\($0.displayName): \($0.message)" },
                activeCandidateID: state.activeCandidateID,
                candidateDetail: { candidateDetail($0) },
                onProviderChange: { selectProvider($0, for: requestKind) },
                onSearch: { fields in
                    state.searchLimit = Self.searchPageSize
                    search(fields)
                },
                onClear: invalidateSearch,
                onCandidateActivate: activateCandidate,
                onLoadMore: loadMoreAction,
                isLoadingMore: state.isLoadingMore,
                onRetry: retryAction,
                leadingContent: {
                    RequestKindSelector(
                        selection: $kind,
                        isDisabled: state.isSearching || state.isLoadingMore
                    )
                }
            )
        }

        private var kindSelectionSurface: some View {
            List {
                RequestKindSelector(
                    selection: $kind,
                    isDisabled: isLoadingProviders
                )

                Section {
                    Group {
                        if let message = state.errorMessage {
                            ContentUnavailableView {
                                Label("Couldn’t Load Providers", systemImage: "exclamationmark.triangle")
                            } description: {
                                Text(message)
                            } actions: {
                                PrismediaButton(
                                    "Try Again",
                                    systemImage: "arrow.clockwise",
                                    variant: .prominent
                                ) {
                                    Task { await loadProviders(force: true) }
                                }
                            }
                        } else {
                            ContentUnavailableView(
                                "Choose a Media Type",
                                systemImage: "square.grid.2x2",
                                description: Text(
                                    "Select a type above to see its available providers and search fields.")
                            )
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 180)
                }
            }
            .prismediaScreenBackground()
            .accessibilityIdentifier("request.kind-selection")
        }

        private var candidates: [AdministrativeEntitySearchCandidate] {
            guard let kind else { return [] }
            return state.results.compactMap { result in
                RequestCandidatePolicy.route(for: result, kind: kind) == nil ? nil : result.pluginCandidate
            }
        }

        private func noProviderMessage(
            for kind: RequestKindDefinition
        ) -> String {
            if isLoadingProviders { return "Loading installed providers…" }
            return "No enabled, authenticated provider supports \(kind.pluralLabel.lowercased())."
        }

        private var searchStatus: String? {
            if state.isLoadingMore { return "Loading more candidates…" }
            if state.isSearching, !state.results.isEmpty { return "Updating candidates…" }
            if !state.providerWarnings.isEmpty {
                return "\(state.providerWarnings.count) provider warning\(state.providerWarnings.count == 1 ? "" : "s")"
            }
            return nil
        }

        @MainActor
        private func loadProviders(force: Bool = false) async {
            guard force || state.providers.isEmpty, !isLoadingProviders else { return }
            let retainsSearchContent = !state.providers.isEmpty || state.hasSearched
            isLoadingProviders = true
            defer { isLoadingProviders = false }
            state.errorMessage = nil
            if !retainsSearchContent {
                state.flowPhase = .initialDependencyLoading
            }
            do {
                let providers = try await service.providers()
                let defaults = (try? await service.defaultProviderIDs()) ?? [:]
                guard !Task.isCancelled else { return }
                state.providers = providers
                state.defaultProviderIDs = defaults
                reconcileProviderSelection(preferConfiguredDefault: true)
                reconcileSearchPhase()
            } catch {
                guard !Task.isCancelled else { return }
                state.errorMessage = error.localizedDescription
                state.flowPhase = .searchError
            }
        }

        private var canLoadMore: Bool {
            state.hasSearched && !state.results.isEmpty
                && state.results.count >= state.searchLimit
                && state.searchLimit < Self.searchMaxLimit
        }

        private func loadMore() {
            guard let nextLimit = PluginSearchPagingPolicy.nextLimit(after: state.searchLimit) else { return }
            state.searchLimit = nextLimit
            search(state.submittedFields, loadingMore: true)
        }

        private func candidateDetail(_ candidate: AdministrativeEntitySearchCandidate) -> String? {
            guard let result = state.results.first(where: { $0.externalID == candidate.candidateID }) else {
                return nil
            }
            var parts: [String] = []
            if let runtime = result.runtimeMinutes {
                parts.append(Duration.seconds(runtime * 60).formatted(.units(allowed: [.hours, .minutes])))
            }
            if let certification = result.certification, !certification.isEmpty {
                parts.append(certification)
            }
            if let trackCount = result.trackCount {
                parts.append("\(trackCount) tracks")
            }
            return parts.isEmpty ? nil : parts.joined(separator: " · ")
        }

        private func search(
            _ fields: [String: String],
            loadingMore: Bool = false
        ) {
            guard let requestKind = kind,
                let provider = eligibleProviders(for: requestKind).first(where: {
                    $0.id.caseInsensitiveCompare(state.selectedProviderID) == .orderedSame
                })
            else {
                return
            }
            let revision = state.searchRevision.advance()
            let providerID = provider.id
            state.submittedFields = fields
            if loadingMore {
                state.isLoadingMore = true
            } else {
                state.isSearching = true
            }
            state.errorMessage = nil
            state.providerWarnings = []
            state.activeCandidateID = nil
            state.flowPhase = .searching
            Task {
                do {
                    let response = try await service.search(
                        kind: requestKind.rawValue,
                        pluginID: providerID,
                        fields: fields,
                        limit: state.searchLimit
                    )
                    guard state.searchRevision.isCurrent(revision), kind == requestKind,
                        state.selectedProviderID.caseInsensitiveCompare(providerID) == .orderedSame
                    else { return }
                    state.results = response.results
                    state.providerWarnings = response.providerErrors
                    state.hasSearched = true
                    state.flowPhase = response.results.isEmpty ? .empty : .results
                } catch {
                    guard state.searchRevision.isCurrent(revision) else { return }
                    state.hasSearched = true
                    state.errorMessage = error.localizedDescription
                    state.flowPhase = .searchError
                }
                if state.searchRevision.isCurrent(revision) {
                    state.isSearching = false
                    state.isLoadingMore = false
                }
            }
        }

        private func activateCandidate(_ candidate: AdministrativeEntitySearchCandidate) {
            guard let kind,
                let result = state.results.first(where: { $0.externalID == candidate.candidateID }),
                let route = RequestCandidatePolicy.route(for: result, kind: kind)
            else { return }
            state.activeCandidateID = candidate.pluginSearchIdentity
            state.flowPhase = .selection
            if let workspace { workspace.reviewRoute = route } else { reviewRoute = route }
            state.flowPhase = .reviewLoading
        }

        private func resetForKindChange() {
            invalidateSearch()
            guard let kind else {
                state.selectedProviderID = ""
                state.fieldValues = [:]
                return
            }
            let nextProvider = eligibleProviders(for: kind).first
            state.selectedProviderID = nextProvider?.id ?? ""
            state.fieldValues = PluginSearchFieldPolicy.seedValues(
                for: searchFields(for: nextProvider, kind: kind),
                existing: [:],
                title: ""
            )
            reconcileSearchPhase()
        }

        private func invalidateSearch() {
            _ = state.searchRevision.advance()
            state.searchLimit = Self.searchPageSize
            state.submittedFields = [:]
            state.results = []
            state.providerWarnings = []
            state.hasSearched = false
            state.isSearching = false
            state.isLoadingMore = false
            state.errorMessage = nil
            state.activeCandidateID = nil
            reconcileSearchPhase()
        }

        private func retrySearch() {
            let fields =
                state.submittedFields.isEmpty
                ? state.fieldValues
                : state.submittedFields
            search(fields, loadingMore: state.searchLimit > Self.searchPageSize && !state.results.isEmpty)
        }

        private func retryAction() {
            if eligibleProviders.isEmpty {
                Task { await loadProviders(force: true) }
            } else {
                retrySearch()
            }
        }

        /// Pushes the requested entity onto the underlying navigation stack while the review sheet is
        /// still up, then dismisses the sheet in the same update, so it slides away to reveal the entity
        /// instead of the search results. The search stays in the back stack, so Back returns to the
        /// preserved results.
        private func openEntityBehindReview(_ intent: RequestEntityNavigationIntent) {
            onNavigateToEntity(intent)
            reviewRoute = nil
        }

        private func finishReviewDismissal() {
            state.activeCandidateID = nil
            reconcileSearchPhase()
        }

        private func reconcileSearchPhase() {
            if state.isSearching {
                state.flowPhase = .searching
            } else if state.errorMessage != nil {
                state.flowPhase = .searchError
            } else if state.hasSearched {
                state.flowPhase = state.results.isEmpty ? .empty : .results
            } else if kind == nil || hasReadyProvider {
                state.flowPhase = .searchReady
            } else {
                state.flowPhase = .unavailable
            }
        }

        private var hasReadyProvider: Bool {
            !eligibleProviders.isEmpty
        }

        private var eligibleProviders: [AdministrativePlugin] {
            guard let kind else { return [] }
            return eligibleProviders(for: kind)
        }

        private func eligibleProviders(
            for kind: RequestKindDefinition
        ) -> [AdministrativePlugin] {
            RequestIdentifyProviderPreferencePolicy.eligibleProviders(
                state.providers,
                entityKind: kind.pluginEntityKind,
                defaultProviderIDs: state.defaultProviderIDs,
                hidesNsfw: hidesNsfw
            )
        }

        private func searchFields(
            for provider: AdministrativePlugin?,
            kind: RequestKindDefinition
        ) -> [AdministrativePluginSearchField] {
            provider
                .flatMap {
                    PluginSearchFieldPolicy.searchSupport(
                        in: $0,
                        entityKind: kind.pluginEntityKind
                    )
                }?
                .search?
                .fields ?? []
        }

        private func reconcileProviderSelection(
            preferConfiguredDefault: Bool = false
        ) {
            guard let kind else {
                state.selectedProviderID = ""
                return
            }
            let options = eligibleProviders(for: kind)
            let current = options.first {
                $0.id.caseInsensitiveCompare(state.selectedProviderID) == .orderedSame
            }
            let nextProvider = preferConfiguredDefault ? options.first : (current ?? options.first)
            guard state.selectedProviderID != nextProvider?.id else { return }
            state.selectedProviderID = nextProvider?.id ?? ""
            state.fieldValues = PluginSearchFieldPolicy.seedValues(
                for: searchFields(for: nextProvider, kind: kind),
                existing: [:],
                title: ""
            )
        }

        private func selectProvider(
            _ providerID: String,
            for kind: RequestKindDefinition
        ) {
            let provider = eligibleProviders(for: kind).first {
                $0.id.caseInsensitiveCompare(providerID) == .orderedSame
            }
            state.selectedProviderID = provider?.id ?? ""
            state.fieldValues = PluginSearchFieldPolicy.seedValues(
                for: searchFields(for: provider, kind: kind),
                existing: [:],
                title: ""
            )
            invalidateSearch()
        }
    }

    #if DEBUG
        #Preview("Request · Content") {
            RequestFeatureView(
                requestService: RequestPreviewService(scenario: .content),
                kind: .constant(.movie)
            )
        }

        #Preview("Request · Loading") {
            RequestFeatureView(requestService: RequestPreviewService(scenario: .loading))
        }

        #Preview("Request · Empty") {
            RequestFeatureView(
                requestService: RequestPreviewService(scenario: .empty),
                kind: .constant(.movie)
            )
        }

        #Preview("Request · Error") {
            RequestFeatureView(
                requestService: RequestPreviewService(scenario: .error),
                kind: .constant(.movie)
            )
        }

        #Preview("Request · Dark") {
            RequestFeatureView(
                requestService: RequestPreviewService(scenario: .content),
                kind: .constant(.movie)
            )
            .preferredColorScheme(.dark)
        }

        #Preview("Request · Accessibility") {
            RequestFeatureView(
                requestService: RequestPreviewService(scenario: .content),
                kind: .constant(.movie)
            )
            .environment(\.dynamicTypeSize, .accessibility3)
        }
    #endif
#endif
