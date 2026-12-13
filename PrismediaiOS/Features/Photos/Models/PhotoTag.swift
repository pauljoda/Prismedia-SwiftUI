import Foundation

/// A tag and how many of the photos that were asked about have it.
struct PhotoTag: Decodable, Hashable, Identifiable, Sendable {
    let id: UUID
    let name: String
    let count: Int
}
