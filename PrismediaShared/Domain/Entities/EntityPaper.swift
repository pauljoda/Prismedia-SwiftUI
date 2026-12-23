import Foundation

/// Named coloured paper that identifies one family of Entity kinds.
public struct EntityPaper: RawRepresentable, Codable, Hashable, Sendable {
    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }
}
