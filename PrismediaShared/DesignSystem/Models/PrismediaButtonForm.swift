import SwiftUI

enum PrismediaButtonForm: Hashable, Sendable {
    case automatic
    case fill
    /// A single-line label sharing a row with a peer of equal width.
    case splitLabel
    case fillIcon
    case compactIcon

    var buttonBorderShape: ButtonBorderShape {
        switch self {
        case .automatic:
            .automatic
        case .fill, .splitLabel, .fillIcon:
            .capsule
        case .compactIcon:
            .circle
        }
    }

    var requiresSystemImage: Bool {
        switch self {
        case .fillIcon, .compactIcon:
            true
        case .automatic, .fill, .splitLabel:
            false
        }
    }
}
