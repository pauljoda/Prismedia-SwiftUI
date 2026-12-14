#if os(iOS)
    import SwiftUI
    import UIKit

    /// A finger that starts sideways and may then go anywhere. Starting up or down still scrolls.
    struct SlideGesture: UIGestureRecognizerRepresentable {
        enum Phase {
            case began, moved, ended
        }

        let isEnabled: Bool
        /// Called with the place of the finger in the view that has the gesture.
        let onChange: (Phase, CGPoint) -> Void

        func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

        func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
            let recognizer = UIPanGestureRecognizer()
            recognizer.maximumNumberOfTouches = 1
            recognizer.delegate = context.coordinator
            recognizer.isEnabled = isEnabled
            return recognizer
        }

        func updateUIGestureRecognizer(_ recognizer: UIPanGestureRecognizer, context: Context) {
            if recognizer.isEnabled != isEnabled { recognizer.isEnabled = isEnabled }
        }

        func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
            let point = context.converter.localLocation
            switch recognizer.state {
            case .began: onChange(.began, point)
            case .changed: onChange(.moved, point)
            case .ended, .cancelled, .failed: onChange(.ended, point)
            default: break
            }
        }

        final class Coordinator: NSObject, UIGestureRecognizerDelegate {
            func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
                guard let pan = recognizer as? UIPanGestureRecognizer else { return false }
                let speed = pan.velocity(in: pan.view)
                return abs(speed.x) > abs(speed.y)
            }

            /// Scrolling, and swiping back to the page before, wait until it is clear that this is neither.
            func gestureRecognizer(
                _ recognizer: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer
            ) -> Bool {
                other is UIPanGestureRecognizer
            }
        }
    }
#endif
