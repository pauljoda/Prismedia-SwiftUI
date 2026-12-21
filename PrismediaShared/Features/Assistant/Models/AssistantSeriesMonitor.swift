import Foundation

/// A visible AI Upgrade plan and its latest state.
public struct AssistantSeriesMonitor: Decodable, Identifiable, Sendable {
    public let seriesId: UUID
    public let title: String
    public let running: Bool
    public let caughtUp: Bool
    public let preferences: JSONValue?
    public let history: [JSONValue]
    public var id: UUID { seriesId }
}
