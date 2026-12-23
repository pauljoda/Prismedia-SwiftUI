import AVFoundation
import QuartzCore

#if canImport(UIKit)
    import UIKit

    /// Hosts the layer that presents corrected frames. It stays transparent until the first one.
    final class AdjustedVideoLayerView: UIView {
        override static var layerClass: AnyClass { AVSampleBufferDisplayLayer.self }
        var displayLayer: AVSampleBufferDisplayLayer { layer as! AVSampleBufferDisplayLayer }

        func makeRefreshLink(target: Any, selector: Selector) -> CADisplayLink {
            CADisplayLink(target: target, selector: selector)
        }
    }
#elseif canImport(AppKit)
    import AppKit

    /// Hosts the layer that presents corrected frames. It stays transparent until the first one.
    final class AdjustedVideoLayerView: NSView {
        let displayLayer = AVSampleBufferDisplayLayer()

        override init(frame: NSRect) {
            super.init(frame: frame)
            layer = displayLayer
            wantsLayer = true
        }

        func makeRefreshLink(target: Any, selector: Selector) -> CADisplayLink {
            displayLink(target: target, selector: selector)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }
    }
#endif
