import SwiftUI

enum PrismediaButtonForm: Hashable, Sendable {
    case automatic
    /// An action embedded in a content row, with compact corners even in a tall layout.
    case inlineAction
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
        case .inlineAction:
            .roundedRectangle(radius: PrismediaRadius.compact)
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
        case .automatic, .inlineAction, .fill, .splitLabel:
            false
        }
    }
}
