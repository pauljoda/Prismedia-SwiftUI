import SwiftUI

#if os(iOS) || os(macOS)
    struct FavoritesDiscovery: View {
        let service: PersonalDiscoveryService
        let revision: Int
        @State private var shelves: [PersonalDiscoveryShelf] = []
        @State private var errorMessage: String?
        @State private var loading = true

        var body: some View {
            LazyVStack(alignment: .leading, spacing: PrismediaSpacing.extraExtraLarge) {
                if let errorMessage {
                    ContentUnavailableView {
                        Label("Couldn’t Load Suggestions", systemImage: "sparkles")
                    } description: {
                        Text(errorMessage)
                    } actions: {
                        Button("Try Again", systemImage: "arrow.clockwise") { Task { await load() } }
                    }
                } else if loading && shelves.isEmpty {
                    PrismediaLoadingView("Finding suggestions…")
                } else if shelves.isEmpty {
                    ContentUnavailableView(
                        "No Suggestions Yet", systemImage: "sparkles",
                        description: Text("Favorite or rate more titles to find connections in your library.")
                    )
                } else {
                    PersonalDiscoveryShelves(shelves: shelves)
                }
            }
            .task(id: revision) { await load() }
        }

        private func load() async {
            loading = true
            errorMessage = nil
            do {
                let results = try await service.shelves()
                guard !Task.isCancelled else { return }
                shelves = results
            } catch {
                guard !Task.isCancelled else { return }
                errorMessage = error.localizedDescription
            }
            loading = false
        }
    }
#endif
