import Foundation

/// Independent checks let administrators inspect available results when one source fails.
protocol AttentionServicing: Sendable {
    func attentionStorage() async throws -> [AttentionStorageIssue]
    func attentionWork() async throws -> AttentionWork
    func attentionUnorganizedCount() async throws -> Int
    func fetchEntityThumbnails(ids: [UUID]) async throws -> [EntityThumbnail]

    /// Queues only routine scans for the given root. Zero means no new jobs.
    func retryStorageScan(rootID: UUID) async throws -> Int
}
