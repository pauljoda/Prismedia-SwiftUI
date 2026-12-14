import Foundation

/// Words for the rules of a smart album.
enum PhotoRuleText {
    /// What a comparison asks for, such as `hiking or beach`.
    static func detail(_ condition: PhotoRuleCondition, libraries: [PhotoLibrary]) -> String? {
        guard let field = condition.field else { return nil }
        let comparison = condition.comparison
        let values = values(condition, field, libraries)
        guard !comparison.isComplete else { return comparison.title(for: field) }
        guard !values.isEmpty else { return nil }
        return switch comparison {
        case .isAny: values.formatted(.list(type: .or))
        case .isNone: String(localized: "Not \(values.formatted(.list(type: .or)))")
        case .between where condition.value.days.count == 2:
            PhotoDateText.days(PhotoDayRange(first: condition.value.days[0], last: condition.value.days[1]))
        case .between: values.joined(separator: " – ")
        case .equals: values[0]
        default: "\(comparison.title(for: field)) \(values[0])"
        }
    }

    private static func values(
        _ condition: PhotoRuleCondition, _ field: PhotoRuleField, _ libraries: [PhotoLibrary]
    ) -> [String] {
        switch field.input {
        case .tags, .people, .text: condition.value.texts.filter { !$0.isEmpty }
        case .library:
            condition.value.texts.compactMap { id in
                libraries.first { $0.id == UUID(uuidString: id) }?.label
            }
        case .day: condition.value.days.map { PhotoDateText.date($0) }
        case .stars: condition.value.numbers.map { "\($0.formatted()) ★" }
        case .number(let unit, let size): condition.value.numbers.map { "\(($0 / size).formatted()) \(unit)" }
        case .flag: []
        }
    }
}
