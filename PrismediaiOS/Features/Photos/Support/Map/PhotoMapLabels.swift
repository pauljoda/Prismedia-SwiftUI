import CoreGraphics
import Foundation

/// Finds room for the names on the map.
enum PhotoMapLabels {
    struct Label: Hashable, Sendable {
        let text: String
        let point: PhotoMapPoint
        /// Distance of the middle of the text from its spot, in points.
        var offset = 0.0
        /// Names of places with photos stand out from other towns.
        var isPlace = false
    }

    private static let margin = 6.0

    /// The names that fit, the most important first. A name never covers another one or a photo.
    ///
    /// - Parameters:
    ///   - labels: What to place, the most important first.
    ///   - covered: What is already there.
    static func fitting(
        _ labels: [Label], camera: PhotoMapCamera, size: CGSize, covered: [CGRect], measure: (Label) -> CGSize
    ) -> [Label] {
        var taken = covered
        return labels.filter { label in
            let position = camera.position(of: label.point, in: size)
            // Just outside, names wait to be moved into view.
            guard (-size.width / 4...size.width * 1.25).contains(position.x),
                (-size.height / 4...size.height * 1.25).contains(position.y)
            else { return false }
            let measured = measure(label)
            let frame = CGRect(
                x: position.x - measured.width / 2, y: position.y + label.offset - measured.height / 2,
                width: measured.width, height: measured.height)
            guard !taken.contains(where: { $0.intersects(frame) }) else { return false }
            taken.append(frame.insetBy(dx: -margin, dy: -margin / 2))
            return true
        }
    }
}
