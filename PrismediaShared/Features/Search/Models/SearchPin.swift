import Foundation

/// An account's named Home shelf. Only the criteria are stored, never the results.
struct SearchPin: Identifiable, Decodable, Hashable, Sendable {
    let id: UUID
    let name: String
    let criteria: SearchPinCriteria
}
