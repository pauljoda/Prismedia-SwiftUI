import Foundation

/// How the rules of a group work together.
enum PhotoRuleMatch: CaseIterable, Codable, Hashable, Sendable {
    case all, any
    /// Photos that match every rule are left out.
    case notAll

    private var code: String {
        switch self {
        case .all: PrismediaContractCodes.CollectionRuleGroupOperator.and
        case .any: PrismediaContractCodes.CollectionRuleGroupOperator.or
        case .notAll: PrismediaContractCodes.CollectionRuleGroupOperator.not
        }
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let code = try container.decode(String.self)
        guard let match = Self.allCases.first(where: { $0.code == code }) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unrecognized match: \(code)")
        }
        self = match
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(code)
    }

    var title: String {
        switch self {
        case .all: String(localized: "All")
        case .any: String(localized: "Any")
        case .notAll: String(localized: "Not All")
        }
    }
}
