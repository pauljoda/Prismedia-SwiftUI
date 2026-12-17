import SwiftUI

enum PrismediaButtonForm: Hashable, Sendable {
    case automatic
    case fill
    /// A single-line label sharing a row with a peer of equal width.
    case splitLabel
    case fillIcon
    case compactIcon
    /// A circular accessory aligned with full-height fields and actions.
    case actionIcon

    var buttonBorderShape: ButtonBorderShape {
        switch self {
        case .automatic:
            .automatic
        case .fill, .splitLabel, .fillIcon:
            .capsule
        case .compactIcon, .actionIcon:
            .circle
        }
    }

    var requiresSystemImage: Bool {
        switch self {
        case .fillIcon, .compactIcon, .actionIcon:
            true
        case .automatic, .fill, .splitLabel:
            false
        }
    }
}
