import Foundation

/// An episode a series' metadata provider lists that is not in the library.
public struct AssistantProviderEpisode: Decodable, Hashable, Sendable, Identifiable {
    public let seriesId: UUID
    public let seriesTitle: String
    public let seasonNumber: Int
    public let episodeNumber: Int
    public let title: String
    public let overview: String?
    public let airDate: String?
    /// The wanted placeholder for this slot, when the library already tracks it.
    public let localEntityId: UUID?
    public let request: AssistantProviderRequestTarget

    public var id: String { "\(seriesId)-\(seasonNumber)-\(episodeNumber)" }
}
