#if os(iOS)
    import SwiftUI
    import UIKit

    /// Recognize a hold only on the system Browse item, leaving other tab and content gestures alone.
    struct BrowseTabHold: UIGestureRecognizerRepresentable {
        static let identifier = "shell.tab.browse"
        let enabled: Bool
        let action: () -> Void

        func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

        func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
            let hold = UILongPressGestureRecognizer()
            hold.delaysTouchesBegan = true
            hold.minimumPressDuration = 0.65
            hold.isEnabled = enabled
            hold.delegate = context.coordinator
            return hold
        }

        func updateUIGestureRecognizer(_ hold: UILongPressGestureRecognizer, context: Context) {
            hold.isEnabled = enabled
        }

        func handleUIGestureRecognizerAction(_ hold: UILongPressGestureRecognizer, context: Context) {
            guard enabled, hold.state == .began else { return }
            action()
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        }

        final class Coordinator: NSObject, UIGestureRecognizerDelegate {
            func gestureRecognizer(
                _ gestureRecognizer: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer
            ) -> Bool {
                // The vertical bar can host selection gestures outside the SwiftUI shell.
                // Only Browse touches reach this recognizer. Defer selection until the hold fails.
                true
            }

            func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
                var view = touch.view
                while let candidate = view {
                    if candidate.accessibilityIdentifier == BrowseTabHold.identifier { return true }
                    // A vertical bar can present its tab controls without identifiers on
                    // first launch. Only accept the localized tab, never a content button.
                    if let control = candidate as? UIControl {
                        return control.accessibilityIdentifier == nil
                            && !(control is UIButton)
                            && control.accessibilityTraits.contains(.button)
                            && control.accessibilityLabel == String(localized: "Browse")
                    }
                    view = candidate.superview
                }
                return false
            }
        }
    }
#endif
