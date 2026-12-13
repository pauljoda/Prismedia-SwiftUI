import Foundation

/// A library that can hold photos.
struct PhotoLibrary: Decodable, Hashable, Identifiable, Sendable {
    let id: UUID
    let label: String
    let isNsfw: Bool
    let scanImages: Bool
}
