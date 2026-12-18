import Foundation

protocol PersonalActivityLoading: ConsumptionStatisticsLoading {
    func history(_ query: ConsumptionHistoryQuery) async throws -> ConsumptionHistoryResponse
    func unfinished(_ query: EntityListQuery, search: String, limit: Int) async throws -> EntityListResponse
    func setDismissed(_ dismissed: Bool, id: UUID) async throws
    func completePlayback(id: UUID) async throws
}
