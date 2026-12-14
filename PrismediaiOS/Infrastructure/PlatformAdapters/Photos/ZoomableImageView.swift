#if os(iOS)
    import UIKit

    final class ZoomableImageView: UIScrollView, UIScrollViewDelegate {
        var onTap: () -> Void = {}
        private let imageView = UIImageView()
        private var laidOutSize = CGSize.zero

        init() {
            super.init(frame: .zero)
            delegate = self
            showsHorizontalScrollIndicator = false
            showsVerticalScrollIndicator = false
            contentInsetAdjustmentBehavior = .never
            decelerationRate = .fast
            // Bars float over the picture without darkening it.
            for edge in [topEdgeEffect, bottomEdgeEffect, leftEdgeEffect, rightEdgeEffect] { edge.isHidden = true }
            addSubview(imageView)

            let doubleTap = UITapGestureRecognizer(target: self, action: #selector(toggleZoom))
            doubleTap.numberOfTapsRequired = 2
            addGestureRecognizer(doubleTap)
            let tap = UITapGestureRecognizer(target: self, action: #selector(tapped))
            tap.require(toFail: doubleTap)
            addGestureRecognizer(tap)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("Not used from a storyboard") }

        func show(_ image: CGImage) {
            guard imageView.image?.cgImage !== image else { return }
            // A sharper version of the same picture keeps the current zoom.
            let keepsZoom = imageView.image.map { Self.hasSameShape($0.size, image) } ?? false
            imageView.image = UIImage(cgImage: image)
            if !keepsZoom { laidOutSize = .zero }
            setNeedsLayout()
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            if laidOutSize != bounds.size { fit() }
            center()
        }

        func viewForZooming(in scrollView: UIScrollView) -> UIView? { imageView }

        func scrollViewDidZoom(_ scrollView: UIScrollView) { center() }

        private func fit() {
            guard let size = imageView.image?.size, size.width > 0, size.height > 0, bounds.width > 0 else { return }
            laidOutSize = bounds.size
            zoomScale = 1
            let scale = min(bounds.width / size.width, bounds.height / size.height)
            imageView.frame = CGRect(x: 0, y: 0, width: size.width * scale, height: size.height * scale)
            contentSize = imageView.frame.size
            minimumZoomScale = 1
            // Far enough to see each pixel, and to fill the screen with any picture.
            let fill = max(bounds.width / imageView.frame.width, bounds.height / imageView.frame.height)
            maximumZoomScale = max(4, fill, 2 / scale / max(1, traitCollection.displayScale))
        }

        private func center() {
            contentInset = UIEdgeInsets(
                top: max(0, (bounds.height - imageView.frame.height) / 2),
                left: max(0, (bounds.width - imageView.frame.width) / 2), bottom: 0, right: 0)
        }

        @objc private func tapped() { onTap() }

        @objc private func toggleZoom(_ tap: UITapGestureRecognizer) {
            guard zoomScale <= 1.01 else { return setZoomScale(1, animated: true) }
            let scale = min(maximumZoomScale, 2.5)
            let point = tap.location(in: imageView)
            let size = CGSize(width: bounds.width / scale, height: bounds.height / scale)
            zoom(
                to: CGRect(x: point.x - size.width / 2, y: point.y - size.height / 2, width: size.width, height: size.height),
                animated: true)
        }

        private static func hasSameShape(_ size: CGSize, _ image: CGImage) -> Bool {
            abs(size.width * CGFloat(image.height) / (size.height * CGFloat(image.width)) - 1) < 0.02
        }
    }
#endif
