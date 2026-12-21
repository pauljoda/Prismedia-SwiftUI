import Foundation

/// UTC usage from the server, available to administrators.
public struct AssistantUsageReport: Decodable, Sendable {
    public let today: AssistantConsumption
    public let month: AssistantConsumption
}
