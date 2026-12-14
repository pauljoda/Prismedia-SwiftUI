import Foundation
import Observation

/// What a person is looking at in the photos of a page. It outlives the page when an iPhone is folded.
@Observable
@MainActor
final class PhotoBrowserVisit {
    struct Request: Hashable {
        let filters: PhotoFilters
        let contentRevision: Int
        let allowsNsfwContent: Bool
    }

    let store: PhotoTimelineStore
    let selection = PhotoSelection()
    /// What was chosen in the menu.
    var filters = PhotoFilters()
    /// What the store was last loaded for.
    @ObservationIgnored var loadedRequest: Request?
    /// A day to show once the page has been laid out again.
    @ObservationIgnored var pendingDay: LocalDay?
    /// The photos as they were last laid out. Every page lays them out again for its own width.
    @ObservationIgnored var grid: PhotoGrid?

    init(service: any PhotoTimelineLoading) {
        store = PhotoTimelineStore(service: service)
    }
}
