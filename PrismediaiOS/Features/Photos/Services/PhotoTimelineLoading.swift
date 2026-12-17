import Foundation

/// Reads photos in the order they were taken.
protocol PhotoTimelineLoading: Sendable {
    func timeline(_ filters: PhotoFilters) async throws -> PhotoTimeline
    /// Photos by position in the timeline.
    func photos(_ filters: PhotoFilters, offset: Int, limit: Int) async throws -> PhotoPage
    /// One photo to represent each day. Days without photos are left out.
    func covers(_ filters: PhotoFilters, days: [LocalDay]) async throws -> [LocalDay: EntityThumbnail]
}
