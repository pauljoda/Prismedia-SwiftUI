import Foundation

extension PrismediaAPIClient: AttentionServicing {
    func attentionStorage() async throws -> [AttentionStorageIssue] {
        try await send(
            [AttentionStorageIssue].self, path: "/api/attention/storage",
            queryItems: [administrativeNsfwVisibilityQueryItem])
    }

    func attentionWork() async throws -> AttentionWork {
        try await send(
            AttentionWork.self, path: "/api/attention/work",
            queryItems: [administrativeNsfwVisibilityQueryItem])
    }

    func attentionUnorganizedCount() async throws -> Int {
        let query = EntityListQuery(
            kinds: SearchHubKindCatalog.kinds, sort: PrismediaContractCodes.EntityListSort.relevance,
            organized: false, hasFile: true)
        return try await listEntities(query, limit: 1).totalCount
    }

    func retryStorageScan(rootID: UUID) async throws -> Int {
        try await send(
            AdministrativeFileOperationResponse.self,
            path: "/api/attention/storage/\(rootID.uuidString.lowercased())/retry",
            method: "POST", queryItems: [administrativeNsfwVisibilityQueryItem]
        ).scansQueued
    }
}
