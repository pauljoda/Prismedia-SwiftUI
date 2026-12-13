import Foundation

/// What every Photos page works with.
struct PhotosDependencies: Sendable {
    let service: any PhotosServicing
    let detail: EntityDetailDependencies
    let userID: UUID
    /// Administrators change dates, places, and tags, delete photos, and review them.
    let isAdministrator: Bool
}
