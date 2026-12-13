#if os(iOS)
    import SwiftUI
    import UIKit

    /// A picture that fits its space and can be pinched, double-tapped, and dragged. Dragging past the edge of
    /// a picture moves on to the next page of the pager around it.
    struct ZoomableImage: UIViewRepresentable {
        let image: CGImage
        /// Zooms back out when this becomes false.
        let isActive: Bool
        let onTap: () -> Void

        func makeUIView(context: Context) -> ZoomableImageView {
            ZoomableImageView()
        }

        func updateUIView(_ view: ZoomableImageView, context: Context) {
            view.onTap = onTap
            view.show(image)
            if !isActive, view.zoomScale != 1 { view.setZoomScale(1, animated: false) }
        }
    }
#endif
