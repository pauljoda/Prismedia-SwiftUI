import SwiftUI

#if os(iOS) || os(macOS)
    struct RequestActivityReleasesSection: View {
        @State private var visibleCount = 10
        @State private var sort = RequestActivityReleaseSort.bestMatch
        @State private var showsOnlyRelevant = true
        @Environment(\.horizontalSizeClass) private var width
        @Environment(\.dynamicTypeSize) private var dynamicType
        @State private var query = ""
        @State private var overrideCandidate: RequestActivityReleaseCandidate?
        private var usesDenseLayout: Bool { width == .regular && !dynamicType.isAccessibilitySize }
        @State private var candidatePendingBlocklist: RequestActivityReleaseCandidate?

        let candidates: [RequestActivityReleaseCandidate]
        let canPickRelease: Bool
        let isLoading: Bool
        let isBusy: Bool
        let activeAction: RequestActivityCandidateAction?
        let onDownload: (RequestActivityReleaseCandidate) -> Void
        let onBlocklist: (RequestActivityReleaseCandidate) -> Void

        init(
            candidates: [RequestActivityReleaseCandidate],
            canPickRelease: Bool,
            isLoading: Bool = false,
            isBusy: Bool,
            activeAction: RequestActivityCandidateAction? = nil,
            onDownload: @escaping (RequestActivityReleaseCandidate) -> Void,
            onBlocklist: @escaping (RequestActivityReleaseCandidate) -> Void
        ) {
            self.candidates = candidates
            self.canPickRelease = canPickRelease
            self.isLoading = isLoading
            self.isBusy = isBusy
            self.activeAction = activeAction
            self.onDownload = onDownload
            self.onBlocklist = onBlocklist
        }

        #if DEBUG
            init(
                previewCandidates candidates: [RequestActivityReleaseCandidate],
                canPickRelease: Bool = true,
                isLoading: Bool = false,
                isBusy: Bool = false,
                activeAction: RequestActivityCandidateAction? = nil,
                showsOnlyRelevant: Bool = true,
                sort: RequestActivityReleaseSort = .bestMatch,
                candidatePendingBlocklist: RequestActivityReleaseCandidate? = nil
            ) {
                self.init(
                    candidates: candidates,
                    canPickRelease: canPickRelease,
                    isLoading: isLoading,
                    isBusy: isBusy,
                    activeAction: activeAction,
                    onDownload: { _ in },
                    onBlocklist: { _ in }
                )
                _showsOnlyRelevant = State(initialValue: showsOnlyRelevant)
                _sort = State(initialValue: sort)
                _candidatePendingBlocklist = State(initialValue: candidatePendingBlocklist)
            }
        #endif

        var body: some View {
            VStack(alignment: .leading, spacing: PrismediaSpacing.medium) {
                header
                if !candidates.isEmpty { controls }
                candidateContent
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .onChange(of: query) { visibleCount = pageSize }
            .onChange(of: candidates) {
                visibleCount = pageSize
            }
            .onChange(of: sort) {
                visibleCount = pageSize
            }
            .onChange(of: showsOnlyRelevant) {
                visibleCount = pageSize
            }
            .confirmationDialog(
                "Download despite the warning?",
                isPresented: Binding(
                    get: { overrideCandidate != nil },
                    set: { if !$0 { overrideCandidate = nil } }
                ),
                titleVisibility: .visible
            ) {
                Button("Download Anyway") {
                    guard let selected = overrideCandidate, !isBusy, canPickRelease,
                        candidates.contains(selected), RequestActivityReleasePolicy.canManuallyQueue(selected)
                    else { return }
                    overrideCandidate = nil
                    onDownload(selected)
                }
                Button("Cancel", role: .cancel) { overrideCandidate = nil }
            } message: {
                if let selected = overrideCandidate {
                    Text("\(RequestActivityReleasePolicy.displayTitle(for: selected))\n\(RequestActivityReleasePolicy.rejectionText(selected))")
                }
            }
            .confirmationDialog(
                "Block this release?",
                isPresented: blocklistConfirmationIsPresented,
                titleVisibility: .visible
            ) {
                Button("Blocklist Release", role: .destructive) { confirmBlocklist() }
                Button("Cancel", role: .cancel) { candidatePendingBlocklist = nil }
            } message: {
                if let candidatePendingBlocklist {
                    Text(
                        "\(RequestActivityReleasePolicy.displayTitle(for: candidatePendingBlocklist)) will not be downloaded now or offered by future searches. You can allow it again from Blocklist settings."
                    )
                }
            }
        }

        private var header: some View {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: PrismediaSpacing.small) {
                    headerTitle
                    headerCount
                }
                VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
                    headerTitle
                    headerCount
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
        }

        private var headerTitle: some View {
            Text("Release Candidates")
                .font(.headline)
                .foregroundStyle(PrismediaColor.textPrimary)
        }

        private var headerCount: some View {
            Text("\(eligibleCount) eligible · \(candidates.count) total")
                .font(.caption.monospacedDigit())
                .foregroundStyle(PrismediaColor.textSecondary)
        }

        private var controls: some View {
            VStack(alignment: .leading, spacing: PrismediaSpacing.medium) {
                PrismediaGlassButtonGroup(spacing: PrismediaSpacing.medium) {
                    PrismediaFilterField(
                        label: "Filter releases or indexers",
                        prompt: dynamicType.isAccessibilitySize ? "Filter" : "Filter releases",
                        text: $query
                    )
                    sortMenu
                        .fixedSize()
                }
                relevanceToggle
            }
        }

        @ViewBuilder
        private var relevanceToggle: some View {
            if rejectedCount > 0 {
                Toggle(isOn: $showsOnlyRelevant) {
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .firstTextBaseline, spacing: PrismediaSpacing.small) { relevanceLabel }
                        VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) { relevanceLabel }
                    }
                }
                .font(.subheadline)
                .frame(maxWidth: .infinity)
            }
        }

        @ViewBuilder
        private var relevanceLabel: some View {
            Text("Show Only Relevant")
            if hiddenCount > 0 {
                Text("\(hiddenCount) hidden")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(PrismediaColor.textSecondary)
            }
        }

        private var sortMenu: some View {
            PrismediaButton(
                "Sort releases: \(sort.title)",
                systemImage: "arrow.up.arrow.down",
                form: .actionIcon
            ) {
                ForEach(RequestActivityReleaseSort.allCases, id: \.self) { option in
                    Button {
                        sort = option
                    } label: {
                        if sort == option {
                            Label(option.title, systemImage: "checkmark")
                        } else {
                            Text(option.title)
                        }
                    }
                }
            }
            .prismediaCompactActionControlSize()
        }

        @ViewBuilder
        private var candidateContent: some View {
            if isLoading {
                PrismediaLoadingView("Loading release candidates…")
                    .frame(minHeight: 240)
            } else if candidates.isEmpty {
                RequestActivityStatePlaceholder(
                    title: "No Releases Found",
                    message: "No indexer returned a matching release for this title.",
                    systemImage: "magnifyingglass"
                )
            } else if visibleCandidates.isEmpty, !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                ContentUnavailableView {
                    Label("No Matching Releases", systemImage: "magnifyingglass")
                } actions: {
                    Button("Clear Search") { query = "" }
                }
            } else if visibleCandidates.isEmpty {
                RequestActivityStatePlaceholder(
                    title: "All Releases Are Blocked",
                    message: "Turn off Show Only Relevant to review blocked results.",
                    systemImage: "hand.raised"
                )
            } else if usesDenseLayout {
                ViewThatFits(in: .horizontal) {
                    denseCandidates
                    cardCandidates
                }
            } else {
                cardCandidates
            }
        }

        private var cardCandidates: some View {
            VStack(alignment: .leading, spacing: PrismediaSpacing.medium) {
                ForEach(visibleCandidates) { candidate in
                    candidateRow(candidate, layout: .card)
                }
                if remainingCount > 0 { loadMoreButton }
            }
        }

        private var denseCandidates: some View {
            VStack(spacing: 0) {
                Grid(alignment: .leading, horizontalSpacing: PrismediaSpacing.medium) {
                    denseHeader
                    Divider().gridCellColumns(6)
                    ForEach(visibleCandidates) { candidate in
                        candidateRow(candidate, layout: .dense)
                    }
                }
                if remainingCount > 0 {
                    Divider()
                    loadMoreButton
                        .padding(PrismediaSpacing.medium)
                }
            }
            .padding(.horizontal, PrismediaSpacing.medium)
            .prismediaPanel()
        }

        private var denseHeader: some View {
            GridRow {
                sortHeader("Release", ascending: .titleAscending, descending: .titleDescending)
                    .gridColumnAlignment(.leading)
                sortHeader("Indexer", ascending: .indexerAscending, descending: .indexerDescending)
                    .gridColumnAlignment(.leading)
                sortHeader("Size", ascending: .sizeAscending, descending: .sizeDescending)
                    .gridColumnAlignment(.trailing)
                sortHeader("Seeders", ascending: .seedersAscending, descending: .seedersDescending)
                    .gridColumnAlignment(.trailing)
                Button {
                    sort = .bestMatch
                } label: {
                    HStack(spacing: PrismediaSpacing.extraSmall) {
                        Text("Score")
                        if sort == .bestMatch {
                            Image(systemName: "chevron.down")
                                .accessibilityHidden(true)
                        }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Sort by best match")
                .gridColumnAlignment(.trailing)
                Text("Actions")
                    .gridColumnAlignment(.trailing)
            }
            .font(.caption2.weight(.semibold))
            .foregroundStyle(PrismediaColor.textSecondary)
            .textCase(.uppercase)
            .padding(.vertical, PrismediaSpacing.small)
        }

        private func sortHeader(
            _ title: String,
            ascending: RequestActivityReleaseSort,
            descending: RequestActivityReleaseSort
        ) -> some View {
            Button {
                sort = sort == descending ? ascending : descending
            } label: {
                HStack(spacing: PrismediaSpacing.extraSmall) {
                    Text(title)
                    Image(
                        systemName: sort == ascending
                            ? "chevron.up" : sort == descending ? "chevron.down" : "chevron.up.chevron.down"
                    )
                    .accessibilityHidden(true)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Sort by \(title)")
        }

        private func candidateRow(
            _ candidate: RequestActivityReleaseCandidate,
            layout: RequestActivityCandidateLayout
        ) -> some View {
            RequestActivityCandidateRow(
                candidate: candidate,
                layout: layout,
                isDisabled: isBusy || !canPickRelease,
                activeAction: activeAction,
                onDownload: { release in
                    if RequestActivityReleasePolicy.disposition(of: release) == .overridable {
                        overrideCandidate = release
                    } else {
                        onDownload(release)
                    }
                },
                onRequestBlocklist: { candidatePendingBlocklist = $0 }
            )
        }

        private var loadMoreButton: some View {
            PrismediaButton(
                "Load \(nextPageCount) More Releases",
                systemImage: "chevron.down",
                form: .fill
            ) {
                visibleCount += pageSize
            }
            .frame(maxWidth: .infinity)
            .prismediaCompactActionControlSize()
            .padding(.vertical, PrismediaSpacing.small)
        }

        private var filteredCandidates: [RequestActivityReleaseCandidate] {
            RequestActivityReleasePolicy.filteredCandidates(
                candidates,
                showsOnlyRelevant: showsOnlyRelevant,
                query: query
            )
        }

        private var sortedCandidates: [RequestActivityReleaseCandidate] {
            RequestActivityReleasePolicy.sortedCandidates(filteredCandidates, by: sort)
        }

        private var visibleCandidates: ArraySlice<RequestActivityReleaseCandidate> {
            sortedCandidates.prefix(visibleCount)
        }

        private var eligibleCount: Int {
            candidates.count { RequestActivityReleasePolicy.disposition(of: $0) == .eligible }
        }

        private var rejectedCount: Int { candidates.count - eligibleCount }
        private var hiddenCount: Int {
            candidates.count - RequestActivityReleasePolicy.filteredCandidates(
                candidates, showsOnlyRelevant: showsOnlyRelevant
            ).count
        }
        private var remainingCount: Int { max(0, sortedCandidates.count - visibleCount) }
        private var nextPageCount: Int { min(pageSize, remainingCount) }
        private var pageSize: Int { 10 }
        private var blocklistConfirmationIsPresented: Binding<Bool> {
            Binding(
                get: { candidatePendingBlocklist != nil },
                set: { if !$0 { candidatePendingBlocklist = nil } }
            )
        }

        private func confirmBlocklist() {
            guard let candidatePendingBlocklist else { return }
            self.candidatePendingBlocklist = nil
            onBlocklist(candidatePendingBlocklist)
        }
    }

    #if DEBUG
        #Preview("Releases Section") {
            ScrollView {
                RequestActivityReleasesSection(
                    previewCandidates: [
                        RequestActivityPreviewFixtures.candidate,
                        RequestActivityPreviewFixtures.rejectedCandidate,
                    ]
                )
                .padding()
            }
            .background(PrismediaBackdrop())
            .environment(\.artworkPrimaryAccent, PrismediaColor.spectrumCyan)
            .preferredColorScheme(.dark)
        }
    #endif
#endif
