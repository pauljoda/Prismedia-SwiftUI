import SwiftUI

/// Resolve the media pane in the player's coordinate space without moving
/// the live decoder surface between different SwiftUI layout branches.
struct VideoStageBounds: PreferenceKey {
    static var defaultValue: Anchor<CGRect>? { nil }

    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = nextValue() ?? value
    }
}
