import Foundation

/// What every Photos page works with.
struct PhotosDependencies: Sendable {
    let service: any PhotosServicing
    let detail: EntityDetailDependencies
    let userID: UUID
    /// Administrators change dates, places, and tags, delete photos, and review them.
    let isAdministrator: Bool
    let continuity: PhotosContinuity
    /// Whether pages are in the tabs of a narrow screen instead of beside the sidebar.
    let isCompact: Bool
}
