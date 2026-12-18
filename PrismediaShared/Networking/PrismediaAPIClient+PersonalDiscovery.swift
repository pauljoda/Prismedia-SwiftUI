import Foundation

extension PrismediaAPIClient: PersonalDiscoveryLoading {
    func personalDiscovery() async throws -> PersonalDiscoveryResponse {
        try await send(
            PersonalDiscoveryResponse.self,
            path: "/api/entities/personal-discovery",
            queryItems: [nsfwVisibilityQueryItem]
        )
    }
}
