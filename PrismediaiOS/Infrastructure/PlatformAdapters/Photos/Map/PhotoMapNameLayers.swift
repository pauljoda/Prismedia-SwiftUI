#if os(iOS)
    import UIKit

    /// The names of towns and places on the map. They keep their size while the map below them zooms.
    @MainActor
    final class PhotoMapNameLayers {
        let layer = CALayer()
        private var layers: [PhotoMapLabels.Label: CALayer] = [:]
        private var pictures: [String: UIImage] = [:]

        /// Width of the dark edge that keeps names readable over borders.
        private static let edge: CGFloat = 2

        func size(of label: PhotoMapLabels.Label) -> CGSize { picture(of: label).size }

        func show(_ labels: [PhotoMapLabels.Label], scale: CGFloat) {
            let current = Set(labels)
            for (label, layer) in layers where !current.contains(label) {
                layer.removeFromSuperlayer()
                layers[label] = nil
            }
            for label in labels where layers[label] == nil {
                let picture = picture(of: label)
                let layer = CALayer()
                layer.contents = picture.cgImage
                layer.contentsScale = picture.scale
                layer.bounds = CGRect(origin: .zero, size: picture.size)
                self.layer.addSublayer(layer)
                layers[label] = layer
            }
        }

        func move(_ camera: PhotoMapCamera, size: CGSize) {
            for (label, layer) in layers {
                let position = camera.position(of: label.point, in: size)
                // Whole pixels keep the text sharp.
                layer.position = CGPoint(
                    x: (position.x - layer.bounds.width / 2).rounded() + layer.bounds.width / 2,
                    y: (position.y + label.offset - layer.bounds.height / 2).rounded() + layer.bounds.height / 2)
            }
        }

        private func picture(of label: PhotoMapLabels.Label) -> UIImage {
            let key = "\(label.isPlace) \(label.text)"
            if let picture = pictures[key] { return picture }
            if pictures.count > 600 { pictures = [:] }
            let font = UIFontMetrics(forTextStyle: .caption2).scaledFont(
                for: .systemFont(ofSize: label.isPlace ? 12 : 11.5, weight: label.isPlace ? .semibold : .medium),
                maximumPointSize: 17)
            let text = label.text as NSString
            let size = text.size(withAttributes: [.font: font])
            let bounds = CGSize(
                width: (size.width + 2 * Self.edge).rounded(.up), height: (size.height + 2 * Self.edge).rounded(.up))
            let color = UIColor(cgColor: label.isPlace ? PhotoMapPalette.stop : PhotoMapPalette.town)
            let picture = UIGraphicsImageRenderer(size: bounds).image { _ in
                let origin = CGPoint(x: Self.edge, y: Self.edge)
                text.draw(
                    at: origin,
                    withAttributes: [
                        .font: font, .strokeColor: UIColor(cgColor: PhotoMapPalette.sea),
                        .strokeWidth: 100 * 2 * Self.edge / font.pointSize,
                    ])
                text.draw(at: origin, withAttributes: [.font: font, .foregroundColor: color])
            }
            pictures[key] = picture
            return picture
        }
    }
#endif
