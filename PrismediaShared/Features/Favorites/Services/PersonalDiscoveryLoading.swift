protocol PersonalDiscoveryLoading: Sendable {
    func personalDiscovery() async throws -> PersonalDiscoveryResponse
}
