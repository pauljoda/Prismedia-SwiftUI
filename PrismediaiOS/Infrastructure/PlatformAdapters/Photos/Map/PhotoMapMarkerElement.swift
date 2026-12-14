#if os(iOS)
    import UIKit

    /// A marker of the map for VoiceOver.
    final class PhotoMapMarkerElement: UIAccessibilityElement {
        var activate: () -> Void = {}

        override func accessibilityActivate() -> Bool {
            activate()
            return true
        }
    }
#endif
