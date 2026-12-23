import AVFoundation

#if canImport(UIKit)
    import UIKit

    /// Hosts the layer that presents corrected frames. It stays transparent until the first one.
    final class AdjustedVideoLayerView: UIView {
        override static var layerClass: AnyClass { AVSampleBufferDisplayLayer.self }
        var displayLayer: AVSampleBufferDisplayLayer { layer as! AVSampleBufferDisplayLayer }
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

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }
    }
#endif
