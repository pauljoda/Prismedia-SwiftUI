import Foundation

extension AssistantMessagePart {
    /// Whether two data parts occupy the same slot, so a newer one replaces the older.
    func sameDataSlot(as other: AssistantMessagePart) -> Bool {
        switch (self, other) {
        case (.run, .run): true
        case (.evidence(let lhs), .evidence(let rhs)): lhs.ref == rhs.ref
        case (.notice(let lhs, _), .notice(let rhs, _)): lhs == rhs
        default: false
        }
    }
}
