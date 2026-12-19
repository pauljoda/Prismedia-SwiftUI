import Foundation

/// A provider record the request review can open.
public struct AssistantProviderRequestTarget: Decodable, Hashable, Sendable {
    /// A request kind code such as `season`.
    public let kind: String
    public let pluginId: String
    public let namespace: String
    public let value: String
}
