#if os(iOS)
    import SwiftUI

    /// Compares copies or repeated shots and picks the ones to keep.
    struct PhotoReviewGroupsView: View {
        @Environment(PhotosPresenter.self) private var presenter
        @State private var review: PhotoGroupReview
        @State private var isBusy = false
        let photos: PhotosDependencies

        init(list: PhotoReviewList, photos: PhotosDependencies) {
            self.photos = photos
            _review = State(
                initialValue: photos.continuity.state(of: list)
                    ?? PhotoGroupReview(list: list, service: photos.service, trash: PhotoTrash.of(photos.userID)))
        }

        var body: some View {
            ScrollView {
                VStack(spacing: PrismediaSpacing.large) {
                    if let loadError = review.loadError {
                        PrismediaRetryView(title: String(localized: "Couldn’t Compare Photos"), message: loadError) {
                            run { await review.load() }
                        }
                        .padding(PrismediaSpacing.large)
                    }
                    // Shots need to be large to be compared, while copies look the same anyway.
                    if review.list == .duplicates {
                        PhotoPairGrid(minimumWidth: 340) { groups }
                    } else {
                        LazyVStack(spacing: PrismediaSpacing.large) { groups }
                    }
                }
                .padding(PrismediaSpacing.medium)
            }
            .overlay { placeholder }
            .safeAreaBar(edge: .bottom) { summary }
            .prismediaScreenBackground()
            .navigationTitle(review.list.title)
            .prismediaInlineNavigationTitle()
            .toolbar { toolbar }
            .toolbarVisibility(.hidden, for: .tabBar)
            .task { if !review.isLoaded { await review.load() } }
            .carried(review, as: review.list, in: photos)
            .saveAlert(for: review.history)
            .onDisappear { if review.history.hasChanges { photos.detail.onEntityMutated() } }
        }

        private var groups: some View {
            ForEach(review.groups) { group in
                PhotoGroupCard(
                    group: group, areCopies: review.list == .duplicates, isBusy: isBusy,
                    toggle: { review.toggle($0, in: group) },
                    open: {
                        presenter.showCover(PhotoPreviewView(group.members.map(\.photo), opening: $0, photos: photos))
                    },
                    keepAll: { run { await review.keepAll(of: group) } },
                    keepBest: { review.keepBest(in: group) },
                    settle: { run { await review.settle([group]) } }
                )
                .transition(.opacity)
            }
        }

        @ViewBuilder
        private var placeholder: some View {
            if !review.isLoaded, review.loadError == nil {
                PrismediaLoadingView("Comparing Photos")
            } else if review.loadError == nil, review.groups.isEmpty {
                ContentUnavailableView("Nothing to Review", systemImage: "checkmark")
            }
        }

        /// What will go to the trash.
        @ViewBuilder
        private var summary: some View {
            if review.rejectedCount > 0 {
                PhotoBottomButton(
                    title: "Trash \(review.rejectedCount) · \(review.freedBytes.formatted(.byteCount(style: .file)))",
                    systemImage: "trash"
                ) { run { await review.settle(review.decided) } }
                .disabled(isBusy)
                .accessibilityIdentifier("photos.review.settle")
            }
        }

        @ToolbarContentBuilder
        private var toolbar: some ToolbarContent {
            ToolbarItem(placement: .principal) {
                PhotoReviewTitle(list: review.list, left: review.total)
            }
            ToolbarItemGroup(placement: .primaryAction) {
                PrismediaToolbarActionButton("Undo", systemImage: "arrow.uturn.backward") {
                    run { await review.history.undo() }
                }
                .disabled(!review.history.canUndo || isBusy)
                if !review.groups.isEmpty {
                    Menu("More", systemImage: "ellipsis") {
                        Button(
                            review.groups.count < review.total
                                ? "Keep Best in These \(review.groups.count)" : "Keep Best in All",
                            systemImage: "sparkles"
                        ) { review.keepBestInAll() }
                    }
                }
            }
        }

        private func run(_ change: @escaping () async -> Void) {
            isBusy = true
            Task {
                await change()
                isBusy = false
            }
        }
    }

    #if DEBUG
        #Preview("Photo Review Groups") {
            PhotosPreview { PhotoReviewGroupsView(list: .duplicates, photos: $0) }
        }

        #Preview("Photo Review Groups, Empty") {
            PhotosPreview(.empty) { PhotoReviewGroupsView(list: .duplicates, photos: $0) }
        }

        #Preview("Photo Review Groups, Error") {
            PhotosPreview(.failure) { PhotoReviewGroupsView(list: .duplicates, photos: $0) }
        }
    #endif
#endif
