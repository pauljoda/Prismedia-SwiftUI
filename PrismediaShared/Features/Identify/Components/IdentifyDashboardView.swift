import SwiftUI

#if os(iOS) || os(macOS)
    struct IdentifyDashboardView: View {
        @Bindable var session: IdentifySession

        let onOpenKind: (EntityKind) -> Void
        let onReviewItem: (AdministrativeIdentifyQueueItem) -> Void
        let onReviewAll: () -> Void

        @State private var confirmsRemoval = false

        var body: some View {
            let items = session.visibleQueue
            ScrollView {
                LazyVStack(alignment: .leading, spacing: PrismediaSpacing.large) {
                    controls
                    IdentifyBulkStatusView(session: session)
                    if items.isEmpty {
                        emptyQueue
                    } else {
                        ForEach(items) { item in
                            queueRow(item)
                            Divider()
                        }
                    }
                }
                .padding(PrismediaSpacing.large)
                .accessibilityIdentifier("identify.dashboard-queue")
            }
            .searchable(text: $session.queueSearch, prompt: "Search titles, matches or providers")
            .refreshable { await PrismediaRefreshAction.perform { await session.load() } }
            .confirmationDialog(
                "Remove \(session.selectedQueueIDs.count) selected items from Identify?",
                isPresented: $confirmsRemoval,
                titleVisibility: .visible
            ) {
                Button("Remove from Queue", role: .destructive) {
                    Task { await session.rejectSelected() }
                }
            } message: {
                Text("This discards their proposed changes. Your library items and files stay in place.")
            }
            .accessibilityIdentifier("identify.dashboard")
        }

        private var controls: some View {
            VStack(alignment: .leading, spacing: PrismediaSpacing.medium) {
                ViewThatFits(in: .horizontal) {
                    HStack {
                        heading.fixedSize()
                        Spacer()
                        actions.fixedSize()
                    }
                    VStack(alignment: .leading, spacing: PrismediaSpacing.medium) {
                        heading
                        actions
                    }
                }
                if !session.queue.isEmpty || session.queueFilter != nil {
                    filterMenu
                }
                if session.kindSummaries.isEmpty, !session.isLoading {
                    Label("Enable a metadata provider to add items.", systemImage: "puzzlepiece.extension")
                        .font(.subheadline)
                        .foregroundStyle(PrismediaColor.textSecondary)
                }
            }
        }

        private var heading: some View {
            Text("Review queue")
                .font(.title2.bold())
                .fixedSize(horizontal: false, vertical: true)
        }

        private var actions: some View {
            HStack(spacing: PrismediaSpacing.medium) {
                if !session.selectedQueueIDs.isEmpty {
                    Menu {
                        Button("Accept Selected", systemImage: "checkmark") {
                            Task { await session.acceptSelected() }
                        }
                        .disabled(!session.canAcceptQueueSelection)
                        Button("Remove Selected", systemImage: "trash", role: .destructive) {
                            confirmsRemoval = true
                        }
                        Button("Clear Selection", systemImage: "xmark") {
                            session.selectedQueueIDs.removeAll()
                        }
                    } label: {
                        Label("\(session.selectedQueueIDs.count) selected", systemImage: "checkmark.circle")
                    }
                } else {
                    Button("Review All", systemImage: "rectangle.stack", action: onReviewAll)
                        .disabled(session.reviewableIDs.isEmpty)
                    Menu {
                        ForEach(session.kindSummaries) { summary in
                            let title = summary.pendingCount > 0
                                ? "\(summary.kind.groupLabel) · \(summary.pendingCount) queued"
                                : summary.kind.groupLabel
                            Button(title, systemImage: summary.kind.thumbnailFallbackSystemImage) {
                                onOpenKind(summary.kind)
                            }
                            .accessibilityIdentifier("identify.kind.\(summary.kind.rawValue)")
                        }
                    } label: {
                        Label("Find Items", systemImage: "plus")
                    }
                    .disabled(session.kindSummaries.isEmpty)
                }
            }
            .buttonStyle(.glass)
            .disabled(session.isMutatingQueue)
        }

        private var filterMenu: some View {
            let counts = Dictionary(grouping: session.queue) { IdentifyQueueState(rawServerValue: $0.state) }
            let states = Set(counts.keys).union([session.queueFilter].compactMap { $0 })
            return Menu {
                Picker("Queue status", selection: $session.queueFilter) {
                    Text("All (\(session.queue.count))").tag(IdentifyQueueState?.none)
                    ForEach(states.sorted { $0.label < $1.label }, id: \.self) { state in
                        Text("\(state.label) (\(counts[state]?.count ?? 0))").tag(Optional(state))
                    }
                }
            } label: {
                HStack(spacing: PrismediaSpacing.small) {
                    Label(session.queueFilter?.label ?? "All statuses", systemImage: "line.3.horizontal.decrease")
                    Text(session.visibleQueue.count, format: .number).monospacedDigit()
                    Image(systemName: "chevron.down")
                }
                .font(.subheadline.weight(.medium))
                .foregroundStyle(PrismediaColor.textSecondary)
                .frame(minHeight: PrismediaLayout.minimumHitTarget)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("identify.status")
        }

        @ViewBuilder private var emptyQueue: some View {
            if session.isLoading {
                PrismediaLoadingView("Loading queue…")
            } else if session.queueFilter != nil || !session.queueSearch.isEmpty {
                ContentUnavailableView {
                    Label("No Matches", systemImage: "magnifyingglass")
                } actions: {
                    Button("Clear Filters") {
                        session.queueSearch = ""
                        session.queueFilter = nil
                    }
                    .buttonStyle(.glass)
                }
            } else {
                ContentUnavailableView(
                    "Queue Is Clear", systemImage: "checkmark.circle",
                    description: Text("Choose Find Items to match unorganized media.")
                )
            }
        }

        private func queueRow(_ item: AdministrativeIdentifyQueueItem) -> some View {
            HStack(spacing: PrismediaSpacing.small) {
                IdentifyQueueSelectionButton(
                    isSelected: selectionBinding(for: item.entityID), title: item.title)
                Button {
                    onReviewItem(item)
                } label: {
                    IdentifyQueueRow(item: item)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .disabled(!IdentifyQueueState(rawServerValue: item.state).isReviewable)
            }
            .disabled(session.isMutatingQueue)
        }

        private func selectionBinding(for entityID: UUID) -> Binding<Bool> {
            Binding(
                get: { session.selectedQueueIDs.contains(entityID) },
                set: { selected in
                    if selected {
                        session.selectedQueueIDs.insert(entityID)
                    } else {
                        session.selectedQueueIDs.remove(entityID)
                    }
                }
            )
        }

    }

    #if DEBUG
        #Preview("Identify Dashboard") {
            IdentifyDashboardView(
                session: .init(
                    service: AdministrativePreviewService(),
                    browser: IdentifyPreviewEntityBrowser(),
                    initialQueue: [IdentifyPreviewFixtures.reviewItem, IdentifyPreviewFixtures.errorItem],
                    initialProviders: [IdentifyPreviewFixtures.provider]
                ),
                onOpenKind: { _ in },
                onReviewItem: { _ in },
                onReviewAll: {}
            )
            .frame(width: 940, height: 680)
            .background(PrismediaBackdrop())
        }
    #endif
#endif
