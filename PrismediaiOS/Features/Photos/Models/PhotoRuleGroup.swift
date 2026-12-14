import Foundation

/// Rules that decide together which photos a smart album holds.
struct PhotoRuleGroup: Decodable, Hashable, Identifiable, Sendable {
    let id = UUID()
    var match = PhotoRuleMatch.all
    var rules: [PhotoRule] = []

    private enum CodingKeys: String, CodingKey {
        case match = "operator"
        case rules = "children"
    }

    init(_ rules: [PhotoRule] = []) {
        self.rules = rules
    }

    /// Rules for photos with every one of some tags.
    init(tags: [String]) {
        rules = tags.map { .condition(PhotoRuleCondition(.tags, .isAny, .texts([$0]))) }
    }

    var isReady: Bool {
        !rules.isEmpty
            && rules.allSatisfy {
                switch $0 {
                case .condition(let condition): condition.isReady
                case .group(let group): group.isReady
                }
            }
    }
}
