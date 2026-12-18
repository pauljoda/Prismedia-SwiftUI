import Foundation

public struct PrismediaConsumptionStatisticsLoader: ConsumptionStatisticsLoading, Sendable {
    private let client: PrismediaAPIClient

    public init(client: PrismediaAPIClient) {
        self.client = client
    }

    public func loadStatistics(
        _ query: ConsumptionStatisticsQuery
    ) async throws -> ConsumptionStatisticsResponse {
        try await client.fetchConsumptionStatistics(query)
    }

    public func loadThumbnails(ids: [UUID]) async throws -> [EntityThumbnail] {
        try await client.fetchEntityThumbnails(ids: ids)
    }
}

extension PrismediaConsumptionStatisticsLoader: PersonalActivityLoading {
    func history(_ query: ConsumptionHistoryQuery) async throws -> ConsumptionHistoryResponse {
        try await client.fetchConsumptionHistory(query)
    }

    func unfinished(_ query: EntityListQuery, search: String, limit: Int) async throws -> EntityListResponse {
        try await client.listEntityShelf(query, limit: limit, search: search)
    }

    func setDismissed(_ dismissed: Bool, id: UUID) async throws {
        try await client.setContinueDismissed(dismissed, for: id)
    }

    func completePlayback(id: UUID) async throws {
        try await client.updateEntityConsumption(id: id, positionSeconds: nil, completed: true)
    }
}
