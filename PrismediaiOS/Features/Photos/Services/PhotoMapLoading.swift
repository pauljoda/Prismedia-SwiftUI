/// Reads where photos were taken.
protocol PhotoMapLoading: Sendable {
    func mapOverview(_ filters: PhotoFilters) async throws -> PhotoMapOverview
    /// One marker for each place that can be told apart at a zoom level.
    func mapPlaces(_ filters: PhotoFilters, zoom: Int, in view: PhotoArea) async throws -> [PhotoMapPlace]
    /// One square of the map, which ships with the server. Empty where there is nothing but open sea.
    func mapTile(_ id: PhotoMapTileID) async throws -> PhotoMapTile
}
