#if os(iOS)
    import SwiftUI

    /// The lists that help to sort photos, with how many wait in each.
    struct PhotoReviewView: View {
        private struct Request: Hashable {
            let contentRevision: Int
            let trashed: [UUID]
        }

        @Environment(PrismediaAppEnvironment.self) private var environment
        @Environment(PrismediaAppRouter.self) private var router
        @State private var counts: PhotoReviewCounts?
        @State private var errorMessage: String?
        let photos: PhotosDependencies

        private var request: Request {
            Request(contentRevision: environment.contentRevision, trashed: trash.photoIDs)
        }

        var body: some View {
            Group {
                if photos.isCompact { rows } else { cards }
            }
            .prismediaScreenBackground()
            .navigationTitle("Review")
            .task(id: request) { await load() }
            .refreshable { await load() }
            .accessibilityIdentifier("photos.review")
        }

        private var trash: PhotoTrash { PhotoTrash.of(photos.userID) }

        private var rows: some View {
            List {
                failure
                Section {
                    ForEach(PhotoReviewList.allCases) { list in
                        row(list.title, systemImage: list.symbol, count: counts?[list]) { open(.list(list)) }
                    }
                }
                Section {
                    row(String(localized: "Trash"), systemImage: "trash", count: trash.photoIDs.count) {
                        open(.trash)
                    }
                }
            }
            .scrollContentBackground(.hidden)
        }

        private var cards: some View {
            ScrollView {
                failure
                PhotoPairGrid(minimumWidth: 260) {
                    ForEach(PhotoReviewList.allCases) { list in
                        PhotoReviewListCard(
                            title: list.title, systemImage: list.symbol, count: counts?[list], loadID: request,
                            load: { await newest(in: list, limit: $0) }, open: { open(.list(list)) })
                    }
                    PhotoReviewListCard(
                        title: String(localized: "Trash"), systemImage: "trash", count: trash.photoIDs.count,
                        loadID: request,
                        load: { (try? await photos.service.photos(Array(trash.photoIDs.suffix($0)))) ?? [] },
                        open: { open(.trash) })
                }
                .padding(PrismediaSpacing.large)
            }
        }

        @ViewBuilder
        private var failure: some View {
            if let errorMessage, counts == nil {
                PrismediaRetryView(title: String(localized: "Couldn’t Load Review"), message: errorMessage) {
                    Task { await load() }
                }
            }
        }

        private func open(_ page: PhotoReviewPage) { router.open(page: PhotosRoute.reviewPage(page)) }

        private func row(
            _ title: String, systemImage: String, count: Int?, action: @escaping () -> Void
        ) -> some View {
            Button(action: action) {
                HStack {
                    Label(title, systemImage: systemImage)
                    Spacer()
                    if let count {
                        Text(count, format: .number)
                            .monospacedDigit()
                            .foregroundStyle(PrismediaColor.textSecondary)
                    }
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(PrismediaColor.textMuted)
                        .accessibilityHidden(true)
                }
                .frame(minHeight: 32)
                .contentShape(.rect)
            }
            .foregroundStyle(count == 0 ? PrismediaColor.textSecondary : PrismediaColor.textPrimary)
            .accessibilityElement(children: .combine)
        }

        /// The photos a card shows. A card without them still opens its list.
        private func newest(in list: PhotoReviewList, limit: Int) async -> [EntityThumbnail] {
            guard list.isGrouped else {
                let page = try? await photos.service.photosToReview(list, excluding: trash.photoIDs, limit: limit)
                return page?.items ?? []
            }
            let response = try? await photos.service.groupsToReview(list, excluding: trash.photoIDs, limit: limit)
            return response?.groups.compactMap { $0.photos.first?.photo } ?? []
        }

        private func load() async {
            do {
                let counts = try await photos.service.reviewCounts(
                    excluding: PhotoTrash.of(photos.userID).photoIDs)
                guard !Task.isCancelled else { return }
                self.counts = counts
                errorMessage = nil
            } catch {
                if !Task.isCancelled { errorMessage = error.localizedDescription }
            }
        }
    }

    #if DEBUG
        #Preview("Photo Review Lists") {
            PhotosPreview { PhotoReviewView(photos: $0) }
        }

        #Preview("Photo Review Lists, Error") {
            PhotosPreview(.failure) { PhotoReviewView(photos: $0) }
        }
    #endif
#endif
