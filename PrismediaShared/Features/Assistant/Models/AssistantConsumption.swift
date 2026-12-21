import Foundation

/// Plan calls and unpriced requests are excluded from the estimated API subtotal.
public struct AssistantConsumption: Decodable, Sendable {
    public let calls: Int
    public let planCalls: Int
    public let automationCalls: Int
    public let unpricedCalls: Int
    public let estimatedUsd: Double
}
