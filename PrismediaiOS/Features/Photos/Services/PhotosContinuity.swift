import Foundation

/// Keeps what the Photos pages show for as long as any view shows them. Folding or unfolding an iPhone swaps
/// the tabs for the sidebar, and with them the views of every page. The new ones find here what the earlier
/// ones showed.
///
/// Views are counted by how long they exist. During a fold, pages appear and disappear in any order.
@MainActor
final class PhotosContinuity {
    /// Counts as a view of a page while it exists.
    @MainActor
    final class Presence {
        private let page: AnyHashable
        private let continuity: PhotosContinuity

        init(page: AnyHashable, state: AnyObject, continuity: PhotosContinuity) {
            self.page = page
            self.continuity = continuity
            continuity.enter(page, state: state)
        }

        isolated deinit { continuity.leave(page) }
    }

    private var states: [AnyHashable: AnyObject] = [:]
    private var viewCounts: [AnyHashable: Int] = [:]
    private var destinations: [PhotosDestination: PhotosContinuity] = [:]

    /// The pages below a destination. Others may show the same trip or album at the same time.
    func pages(of destination: PhotosDestination) -> PhotosContinuity {
        if let pages = destinations[destination] { return pages }
        let pages = PhotosContinuity()
        destinations[destination] = pages
        return pages
    }

    /// What a page shows in another view, or nil if it opens for the first time.
    func state<State: AnyObject>(of page: some Hashable) -> State? { states[page] as? State }

    private func enter(_ page: AnyHashable, state: AnyObject) {
        states[page] = state
        viewCounts[page, default: 0] += 1
    }

    private func leave(_ page: AnyHashable) {
        viewCounts[page, default: 1] -= 1
        guard viewCounts[page] == 0 else { return }
        Task {
            // The views on the other side of a fold may take a moment.
            try? await Task.sleep(for: .seconds(1))
            guard viewCounts[page] == 0 else { return }
            states[page] = nil
            viewCounts[page] = nil
        }
    }
}
