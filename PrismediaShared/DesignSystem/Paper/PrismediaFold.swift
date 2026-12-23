import SwiftUI

/// The rays every diagonal in Prismedia follows, measured from the prism mark.
enum PrismediaFold {
    /// Horizontal travel for each point of height, from the steepest ray to the flattest.
    static let slopes: [CGFloat] = [0.3268, 0.5008, 0.7002, 0.9424, 1.26, 1.72]

    /// Everything to the left of one ray leaving `pivot`, inside `rect`.
    static func sheet(leftOf slope: CGFloat, from pivot: CGPoint, in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX - rect.width, y: rect.minY - 1))
            path.addLine(to: CGPoint(x: pivot.x + slope * (pivot.y - rect.minY + 1), y: rect.minY - 1))
            path.addLine(to: pivot)
            path.addLine(to: CGPoint(x: rect.minX - rect.width, y: pivot.y))
            path.closeSubpath()
        }
    }
}
