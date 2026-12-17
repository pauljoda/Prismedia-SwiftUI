import SwiftUI

#if os(iOS) || os(macOS)
    struct IdentifyReviewView: View {
        @Environment(\.prismediaPageIsActive) private var pageIsActive
        @Environment(\.scenePhase) private var scenePhase
        @Environment(\.dismiss) private var dismiss
        @Bindable var session: IdentifySession

        var body: some View {
            if let item = session.selectedItem {
                Group {
                    if let proposal = item.proposal, !session.showsSearchForProposal {
                        IdentifyProposalReviewPage(
                            session: session,
                            item: item,
                            proposal: proposal,
                            isRoot: true,
                            onApplied: {
                                if session.selectedItemID == item.entityID || session.selectedItem == nil { dismiss() }
                            },
                            onRejected: { if session.selectedItem == nil { dismiss() } }
                        )
                    } else {
                        IdentifySearchView(session: session, item: item)
                    }
                }
                .navigationTitle(item.title)
                #if os(iOS)
                    .navigationBarTitleDisplayMode(.inline)
                #endif
                .toolbar { reviewNavigation }
                .task(id: searchRefreshTaskID) {
                    guard searchRefreshIsActive else { return }
                    await session.refreshSelectedItem()
                    await pollSearchItemWhileVisible()
                }
                .accessibilityIdentifier("identify.review")
            } else {
                ContentUnavailableView(
                    "Choose an Item", systemImage: "checklist",
                    description: Text("Select an identify queue item to search or review metadata."))
                .toolbar { closeButton }
            }
        }

        private var searchRefreshIsActive: Bool {
            pageIsActive
                && scenePhase == .active
                && session.selectedItemID != nil
                && (session.selectedItem?.proposal == nil || session.showsSearchForProposal)
                && !session.isSearching
                && !session.isSeeking
        }

        private var searchRefreshTaskID: String {
            "\(session.selectedItemID?.uuidString ?? "none"):\(searchRefreshIsActive)"
        }

        private func pollSearchItemWhileVisible() async {
            while searchRefreshIsActive {
                do { try await Task.sleep(for: .seconds(5)) } catch { return }
                guard !Task.isCancelled, searchRefreshIsActive else { return }
                await session.refreshSelectedItem()
            }
        }

        @ToolbarContentBuilder private var closeButton: some ToolbarContent {
            ToolbarItem(placement: .cancellationAction) {
                PrismediaToolbarActionButton("Close", systemImage: "xmark") { dismiss() }
                    .disabled(session.isMutatingQueue)
            }
        }

        @ToolbarContentBuilder private var reviewNavigation: some ToolbarContent {
            closeButton
            if session.showsSearchForProposal, session.selectedItem?.proposal != nil {
                ToolbarItem {
                    Button("Review Match", systemImage: "checklist", action: session.returnToReview)
                        .labelStyle(.iconOnly)
                        .disabled(session.isSearchBusy || session.isMutatingQueue)
                }
            }
            if session.reviewableIDs.count > 1 {
                ToolbarItemGroup {
                    Button(action: session.selectPrevious) {
                        Label("Previous", systemImage: "chevron.left")
                            .labelStyle(.iconOnly)
                    }
                    .accessibilityLabel("Previous")
                    .disabled(session.isSearchBusy || session.isMutatingQueue)

                    Button(action: session.selectNext) {
                        Label("Next", systemImage: "chevron.right")
                            .labelStyle(.iconOnly)
                    }
                    .accessibilityLabel("Next")
                    .disabled(session.isSearchBusy || session.isMutatingQueue)
                }
            }
        }
    }

    #if DEBUG
        #Preview("Review · Proposal") {
            NavigationStack {
                IdentifyReviewView(
                    session: .init(
                        service: AdministrativePreviewService(), browser: IdentifyPreviewEntityBrowser(),
                        initialQueue: [IdentifyPreviewFixtures.reviewItem],
                        initialProviders: [IdentifyPreviewFixtures.provider]))
            }
        }

        #Preview("Review · Empty") {
            NavigationStack {
                IdentifyReviewView(
                    session: .init(service: AdministrativePreviewService(), browser: IdentifyPreviewEntityBrowser()))
            }
        }
    #endif
#endif
