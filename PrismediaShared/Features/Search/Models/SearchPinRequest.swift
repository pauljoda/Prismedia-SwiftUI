import Foundation

/// A rename sends just the new name. A new pin also carries its criteria.
struct SearchPinRequest: Encodable, Sendable {
    static let nameLimit = 60
    let name: String
    let criteria: SearchPinCriteria?

    init(name: String, criteria: SearchPinCriteria? = nil) throws {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (1...Self.nameLimit).contains(trimmed.utf16.count), !trimmed.unicodeScalars.contains(where: {
            $0.properties.generalCategory == .control
        }) else { throw SearchPinError.invalidName }
        self.name = trimmed
        self.criteria = criteria
    }
}
