import Foundation

public struct EntityKind: RawRepresentable, Codable, Hashable, Identifiable, Sendable {
    public let rawValue: String
    public var id: String { rawValue }

    /// Single-title playback uses the same resume and replay rules for movies and individual videos.
    var isStandaloneVideo: Bool { self == .movie || self == .video }

    public init(rawValue: String) {
        self.rawValue = rawValue
    }
}
