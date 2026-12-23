import SwiftUI

/// One sheet's edge in a stack of paper that opens across a whole surface.
struct PrismediaFold: Hashable {
    /// Where the edge meets the bottom: 0 at the first edge, 1 at the last.
    let turn: CGFloat
    /// Horizontal travel for each point of height.
    let slope: CGFloat

    /// Edges for `count` sheets, turning in equal steps from the mark's steepest ray while their feet
    /// spread along the bottom. They share no single point, so the stack never pinches into a beam.
    static func stack(of count: Int) -> [PrismediaFold] {
        let first = Angle.degrees(18.1)
        let last = Angle.degrees(52)
        return (0..<count).map { index in
            let turn = count > 1 ? CGFloat(index) / CGFloat(count - 1) : 0
            return PrismediaFold(turn: turn, slope: tan(first.radians + (last.radians - first.radians) * turn))
        }
    }

    /// Everything to the left of this edge when it stands on the bottom of `rect` at `foot`.
    func sheet(at foot: CGFloat, in rect: CGRect) -> Path {
        Path { path in
            let overhang = rect.width
            path.move(to: CGPoint(x: rect.minX - overhang, y: rect.minY - 1))
            path.addLine(to: CGPoint(x: max(foot + slope * (rect.height + 1), rect.minX - overhang), y: rect.minY - 1))
            path.addLine(to: CGPoint(x: foot, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX - overhang, y: rect.maxY))
            path.closeSubpath()
        }
    }
}
