import SwiftUI

#if os(iOS) || os(macOS)
    struct FavoritesResults: View {
        let selection: FavoritesSelection
        let service: EntityGridService
        let dependencies: EntityDetailDependencies
        let policy: EntityGridActionPolicy
        let revision: Int
        let onClear: () -> Void
        @State private var snapshot = EntityGridSnapshot(configuration: EntityGridConfiguration(
            title: "Favorites", query: FavoritesSelection().query
        ))
        @State private var ratingItem: EntityThumbnail?
        @State private var collectionItem: EntityThumbnail?
        @State private var busy = Set<UUID>()
        @State private var mutationError: String?

        private var configuration: EntityGridConfiguration {
            EntityGridConfiguration(title: selection.section.rawValue, query: selection.query)
        }

        var body: some View {
            LazyVStack(alignment: .leading, spacing: PrismediaSpacing.medium) {
                switch snapshot.state {
                case .idle, .loading:
                    PrismediaLoadingView("Loading titles…")
                case .failed(let message):
                    ContentUnavailableView {
                        Label("Unable to Load", systemImage: "wifi.exclamationmark")
                    } description: {
                        Text(message)
                    } actions: {
                        Button("Try Again", systemImage: "arrow.clockwise") { Task { await refresh() } }
                    }
                case .empty:
                    empty
                case .content:
                    if let message = snapshot.errorMessage { Text(message).font(.callout) }
                    HStack(spacing: PrismediaSpacing.small) {
                        Text("\(snapshot.totalCount) \(snapshot.totalCount == 1 ? "title" : "titles")")
                        Spacer()
                        Text(selection.sort.rawValue)
                    }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(PrismediaColor.textSecondary)
                    EntityThumbnailGrid(
                        items: snapshot.items,
                        mediaSequence: service.mediaSequence(
                            for: snapshot, configuration: configuration, pageSize: configuration.pageSize),
                        minimumColumnWidth: configuration.minimumColumnWidth
                    ) { item, _ in
                        FavoriteThumbnail(
                            item: item, dependencies: dependencies,
                            collectionItems: policy.collectionReferences(in: [item]),
                            onRate: { ratingItem = item }, onFavorite: { toggleFavorite(item) },
                            onCollect: { collectionItem = item }
                        )
                        .disabled(busy.contains(item.id))
                    }
                    .environment(\.usesLibraryGridCaption, true)
                }
                if snapshot.hasNextPage {
                    if let message = snapshot.paginationErrorMessage {
                        Button("Retry", systemImage: "arrow.clockwise") { Task { await loadMore() } }
                            .accessibilityHint(message)
                    } else {
                        ProgressView().frame(maxWidth: .infinity)
                            .task(id: snapshot.nextCursor) { await loadMore() }
                    }
                }
            }
            .task(id: selection) {
                if !selection.term.isEmpty { try? await Task.sleep(for: .milliseconds(240)) }
                guard !Task.isCancelled else { return }
                await refresh()
            }
            .onChange(of: revision) { Task { await refresh(preserving: true) } }
            .sheet(item: $ratingItem) { item in
                if let mutator = dependencies.mutator {
                    FavoritesRatingSheet(item: item, mutator: mutator, onChange: dependencies.onEntityMutated)
                }
            }
            .sheet(item: $collectionItem) { item in
                AddToCollectionSheet(items: policy.collectionReferences(in: [item]))
            }
            .alert("Couldn’t Update Favorite", isPresented: Binding(
                get: { mutationError != nil }, set: { if !$0 { mutationError = nil } }
            )) { Button("OK", role: .cancel) {} } message: { Text(mutationError ?? "") }
        }

        @ViewBuilder
        private var empty: some View {
            if selection.isFiltered || !selection.term.isEmpty {
                ContentUnavailableView {
                    Label("No Matches", systemImage: "magnifyingglass")
                } actions: { Button("Clear Filters", action: onClear) }
            } else if selection.section == .favorites {
                ContentUnavailableView("No Favorites Yet", systemImage: "heart",
                                       description: Text("Tap the heart on a title to save it here."))
            } else {
                ContentUnavailableView("No Ratings Yet", systemImage: "star",
                                       description: Text("Rate a title to find it here."))
            }
        }

        private func refresh(preserving: Bool = false) async {
            snapshot.resetControls(for: configuration)
            snapshot.setSearch(selection.term)
            let request = snapshot.beginFirstPage(configuration: configuration, preservingContent: preserving)
            do {
                let page = try await service.loadFirstPage(request)
                snapshot.receiveFirstPage(page, for: request)
            } catch {
                if Task.isCancelled { snapshot.cancel(request) }
                else { snapshot.failFirstPage(title: configuration.title, for: request) }
            }
        }

        private func loadMore() async {
            guard let request = snapshot.beginNextPage(configuration: configuration) else { return }
            do {
                let page = try await service.loadNextVisiblePage(request)
                snapshot.receiveNextPage(page, for: request)
            } catch {
                if Task.isCancelled { snapshot.cancel(request) }
                else { snapshot.failNextPage(for: request) }
            }
        }

        private func toggleFavorite(_ item: EntityThumbnail) {
            guard let mutator = dependencies.mutator, busy.insert(item.id).inserted else { return }
            Task {
                defer { busy.remove(item.id) }
                do {
                    _ = try await mutator.updateFlags(id: item.id, isFavorite: !item.isFavorite, isNsfw: nil, isOrganized: nil)
                    dependencies.onEntityMutated()
                } catch {
                    mutationError = error.localizedDescription
                }
            }
        }
    }
#endif
