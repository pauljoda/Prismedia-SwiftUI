/// Reads where photos were taken, and names those places.
protocol PhotoMapLoading: Sendable {
    func mapOverview(_ filters: PhotoFilters) async throws -> PhotoMapOverview
    /// One marker for each place that can be told apart at a zoom level.
    func mapPlaces(_ filters: PhotoFilters, zoom: Int, in view: PhotoArea) async throws -> [PhotoMapPlace]
    /// Calls a town something else for everyone, or by its original name again.
    func rename(_ town: PhotoTown, to name: String?) async throws
}
