import Foundation

/// How a rule of a smart album compares what it looks at.
enum PhotoRuleOperator: CaseIterable, Hashable, Sendable {
    case isAny, isNone, contains, lacks, equals, differs, atLeast, atMost, above, below, between, isSet, isMissing
    case isOn, isOff

    private typealias Codes = PrismediaContractCodes.CollectionRuleOperator

    var code: String {
        switch self {
        case .isAny: Codes.in
        case .isNone: Codes.notIn
        case .contains: Codes.contains
        case .lacks: Codes.notContains
        case .equals: Codes.equals
        case .differs: Codes.notEquals
        case .atLeast: Codes.greaterEqual
        case .atMost: Codes.lessEqual
        case .above: Codes.greaterThan
        case .below: Codes.lessThan
        case .between: Codes.between
        case .isSet: Codes.isNotNull
        case .isMissing: Codes.isNull
        case .isOn: Codes.isTrue
        case .isOff: Codes.isFalse
        }
    }

    init?(code: String) {
        guard let match = Self.allCases.first(where: { $0.code == code }) else { return nil }
        self = match
    }

    /// Whether the comparison says everything by itself.
    var isComplete: Bool { [.isSet, .isMissing, .isOn, .isOff].contains(self) }

    /// Whether it compares with several values.
    var takesList: Bool { self == .isAny || self == .isNone }

    func title(for field: PhotoRuleField) -> String {
        let isDay = field.input == .day
        return switch self {
        case .isAny: String(localized: "Any Of")
        case .isNone: String(localized: "None Of")
        case .contains: String(localized: "Contains")
        case .lacks: String(localized: "Does Not Contain")
        case .equals: String(localized: "Is")
        case .differs: String(localized: "Is Not")
        case .atLeast: String(localized: "At Least")
        case .atMost: String(localized: "At Most")
        case .above: isDay ? String(localized: "After") : String(localized: "More Than")
        case .below: isDay ? String(localized: "Before") : String(localized: "Less Than")
        case .between: String(localized: "Between")
        case .isSet: String(localized: "Has Any")
        case .isMissing: String(localized: "Has None")
        case .isOn: String(localized: "Yes")
        case .isOff: String(localized: "No")
        }
    }
}
