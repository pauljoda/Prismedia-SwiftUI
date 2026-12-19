import Foundation

/// Whether the server's assistant has a model and how much dialogue it can search.
public struct AssistantServerStatus: Decodable, Hashable, Sendable {
    public let modelConfigured: Bool
    public let providerName: String?
    public let model: String?
    public let indexedSubtitleTracks: Int
}
