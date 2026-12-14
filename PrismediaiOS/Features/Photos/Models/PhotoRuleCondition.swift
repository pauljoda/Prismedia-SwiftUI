import Foundation

/// One comparison in the rules of a smart album.
///
/// The web can write rules about other media too. Those keep their codes here, so that saving never loses them.
struct PhotoRuleCondition: Decodable, Hashable, Identifiable, Sendable {
    let id = UUID()
    /// Kinds of entities the rule is about, or none for every kind it makes sense for.
    private(set) var entityTypes: [String]
    private(set) var fieldCode: String
    private(set) var operatorCode: String
    var value: PhotoRuleValue

    private enum CodingKeys: String, CodingKey {
        case entityTypes, value
        case fieldCode = "field"
        case operatorCode = "operator"
    }

    init(_ field: PhotoRuleField, _ comparison: PhotoRuleOperator? = nil, _ value: PhotoRuleValue? = nil) {
        let comparison = comparison ?? field.operators[0]
        entityTypes = [EntityKind.image.rawValue]
        fieldCode = field.code
        operatorCode = comparison.code
        self.value = value ?? Self.start(field, comparison)
    }

    /// What is compared. Nil for a rule that only the web can change.
    var field: PhotoRuleField? {
        guard entityTypes == [EntityKind.image.rawValue], let field = PhotoRuleField(code: fieldCode),
            PhotoRuleOperator(code: operatorCode).map(field.operators.contains) == true
        else { return nil }
        return field
    }

    var comparison: PhotoRuleOperator {
        get { PhotoRuleOperator(code: operatorCode) ?? .equals }
        set {
            guard let field else { return }
            let previous = comparison
            operatorCode = newValue.code
            // A value stays as long as the new comparison takes the same kind.
            if previous.isComplete || newValue.isComplete || previous.takesList != newValue.takesList
                || (previous == .between) != (newValue == .between)
            {
                value = Self.start(field, newValue)
            }
        }
    }

    /// Whether everything the rule needs was entered.
    var isReady: Bool {
        guard let field, !comparison.isComplete else { return true }
        let count = comparison == .between ? 2 : 1
        return switch field.input {
        case .stars, .number: value.numbers.count == count
        case .day: value.days.count == count
        case .tags, .people, .library, .text: value.texts.contains { !$0.isEmpty }
        case .flag: true
        }
    }

    /// What a new comparison starts with, so that a date or rating can be seen and changed right away.
    private static func start(_ field: PhotoRuleField, _ comparison: PhotoRuleOperator) -> PhotoRuleValue {
        guard !comparison.isComplete else { return .none }
        let isRange = comparison == .between
        switch field.input {
        case .stars:
            return isRange ? .numbers([3, 5]) : .number(4)
        case .day:
            let today = LocalDay.today()
            let firstOfYear = LocalDay(year: today.year, month: 1, day: 1).wireValue
            return isRange ? .texts([firstOfYear, today.wireValue]) : .text(firstOfYear)
        case .tags, .people, .library, .text, .number, .flag:
            return .none
        }
    }
}
