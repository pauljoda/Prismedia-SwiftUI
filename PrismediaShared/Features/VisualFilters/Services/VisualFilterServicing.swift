import SwiftUI

/// Saved picture settings are shared. The viewer owns any temporary bypass.
protocol VisualFilterServicing: Sendable {
    func state(for entityID: UUID) async throws -> VisualFilterState
    func save(_ adjustments: VisualAdjustments, for entityID: UUID) async throws -> VisualFilterState
    func remove(for entityID: UUID) async throws -> VisualFilterState
    func sources(for entityID: UUID, search: String, offset: Int) async throws -> VisualFilterSourcePage
}

extension EnvironmentValues {
    @Entry var visualFilterService: (any VisualFilterServicing)?
}
