#if os(tvOS)
    import Foundation

    /// A read-only preview of a saved search, identified independently of its name and results.
    struct TVHomePinnedShelf: Identifiable, Sendable {
        let id: UUID
        let title: String
        let items: [EntityThumbnail]
    }

    extension SearchPinService {
        /// Preserve the user's pin order. A missing server feature or failed search must not block Home.
        @MainActor
        func televisionShelves() async -> [TVHomePinnedShelf] {
            guard let pins = try? await list() else { return [] }
            var shelves: [TVHomePinnedShelf] = []
            for pin in pins {
                guard !Task.isCancelled else { return [] }
                guard let results = try? await preview(
                    pin, allowedKinds: TVPlaybackCatalogPolicy.videoKinds, requiringSource: true
                ) else { continue }
                let items = results.filter(TVPlaybackCatalogPolicy.accepts)
                guard !items.isEmpty else { continue }
                shelves.append(.init(id: pin.id, title: pin.name, items: items))
            }
            return shelves
        }
    }
#endif
