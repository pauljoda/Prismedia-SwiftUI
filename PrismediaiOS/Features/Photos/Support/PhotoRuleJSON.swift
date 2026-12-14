import Foundation

/// Writes the rules of a smart album the way the server reads them.
///
/// The server needs `type` to come first in every object, and `JSONEncoder` writes keys in any order.
enum PhotoRuleJSON {
    static func text(_ group: PhotoRuleGroup) throws -> String {
        let rules = try group.rules.map { rule in
            switch rule {
            case .condition(let condition): try text(condition)
            case .group(let group): try text(group)
            }
        }
        return #"{"type":"group","operator":\#(try json(group.match)),"children":[\#(rules.joined(separator: ","))]}"#
    }

    private static func text(_ condition: PhotoRuleCondition) throws -> String {
        let parts = [
            #""type":"condition""#,
            #""entityTypes":\#(try json(condition.entityTypes))"#,
            #""field":\#(try json(condition.fieldCode))"#,
            #""operator":\#(try json(condition.operatorCode))"#,
            #""value":\#(try json(condition.value))"#,
        ]
        return "{\(parts.joined(separator: ","))}"
    }

    private static func json(_ value: some Encodable) throws -> String {
        String(decoding: try JSONEncoder().encode(value), as: UTF8.self)
    }
}
