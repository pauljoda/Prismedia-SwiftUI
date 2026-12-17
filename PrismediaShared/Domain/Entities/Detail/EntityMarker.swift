import Foundation

public struct EntityMarker: Decodable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let seconds: Double
    public let endSeconds: Double?

    /// Keep the detail list, timeline and playback menu in the same chronological order.
    static func playbackMarkers(in detail: EntityDetail) -> [Self] {
        let items = detail.capability(EntityItemsCapability<Self>.self)?.items ?? []
        return items.filter { $0.seconds.isFinite && $0.seconds >= 0 && $0.seconds < Double(Int.max) }
            .sorted { $0.seconds < $1.seconds }
    }

    private enum CodingKeys: String, CodingKey {
        case id, title, seconds, endSeconds
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        title = try container.decode(String.self, forKey: .title)
        seconds = try container.decodeFlexibleDouble(forKey: .seconds)
        endSeconds = try container.decodeFlexibleDoubleIfPresent(forKey: .endSeconds)
    }
}
