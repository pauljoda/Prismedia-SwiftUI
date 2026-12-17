import Foundation
import Observation

#if os(iOS) || os(macOS)
    /// One signed-in workspace. Keep the chosen section, provider query, result
    /// set and pending sheets when a fold replaces the tab shell with a sidebar.
    @MainActor @Observable
    final class RequestWorkspaceSession {
        var section = RequestWorkspaceSection.discover
        var kind: RequestKindDefinition?
        var reviewRoute: RequestReviewRoute?
        var acquisition: RequestActivityDownload?
        var showsSettings = false
        #if os(iOS)
            var webPath: String?
        #endif

        var providers: [AdministrativePlugin] = []
        var defaultProviderIDs: [String: String] = [:]
        var selectedProviderID = ""
        var fieldValues: [String: String] = [:]
        var results: [AdministrativeRequestSearchResult] = []
        var providerWarnings: [AdministrativeRequestProviderError] = []
        var hasSearched = false
        var isSearching = false
        var isLoadingMore = false
        var errorMessage: String?
        var activeCandidateID: PluginSearchCandidateIdentity?
        var searchRevision = RequestLoadRevision()
        var searchLimit = PluginSearchPagingPolicy.pageSize
        var submittedFields: [String: String] = [:]
        var flowPhase = RequestIdentifyFlowPhase.initialDependencyLoading

        func finishReview() {
            activeCandidateID = nil
            flowPhase = results.isEmpty ? .empty : .results
        }
    }
#endif
