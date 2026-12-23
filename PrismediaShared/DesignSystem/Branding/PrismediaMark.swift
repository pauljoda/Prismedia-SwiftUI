import SwiftUI

/// The Play prism: a prism on its side, cut into equal slices of paper. Small sizes carry fewer
/// slices so each one stays clear.
struct PrismediaMark: View {
    var papers = PrismediaPaper.prism
    /// How far each slice has opened from the top edge, front slice first. Missing values are fully open.
    var openness: [Double] = []

    var body: some View {
        Canvas { context, size in
            let scale = min(size.width, size.height) / Self.side
            let placement = CGAffineTransform(
                a: scale, b: 0, c: 0, d: scale,
                tx: (size.width - Self.side * scale) / 2 - Self.origin.x * scale,
                ty: (size.height - Self.side * scale) / 2 - Self.origin.y * scale
            )
            let shadow = GraphicsContext.Filter.shadow(
                color: .black.opacity(0.44), radius: 2.4 * scale, x: 0.6 * scale, y: 1.7 * scale
            )
            let slices = slices(for: min(size.width, size.height))
            let outline = Self.outline.applying(placement)

            var base = context
            base.addFilter(shadow)
            base.fill(outline, with: .color(slices[slices.count - 1]))
            context.clip(to: outline)
            for index in slices.indices.dropLast().reversed() {
                let open = openness.indices.contains(index) ? openness[index] : 1
                guard open > 0 else { continue }
                var layer = context
                layer.addFilter(shadow)
                layer.fill(
                    Self.slice(at: index, of: slices.count, open: open).applying(placement),
                    with: .color(slices[index])
                )
            }
        }
    }

    private func slices(for side: CGFloat) -> [Color] {
        let bright = papers.map(\.bright)
        guard bright.count == 5 else { return bright }
        if side <= 18 { return [bright[0], bright[1], bright[3]] }
        if side <= 28 { return [bright[0], bright[1], bright[2], bright[3]] }
        return bright
    }

    /// The square of the shared artwork the prism is drawn in.
    private static let origin = CGPoint(x: 21.4, y: 10)
    private static let side: CGFloat = 80
    private static let pivot = CGPoint(x: 10.4, y: 113)
    /// The direction of the prism's top-left corner from the pivot, and the slice edges below it.
    private static let closedAngle = 1.4591
    private static let reach = 300.0

    private static let outline = Path { path in
        path.move(to: CGPoint(x: 22.4, y: 17.3))
        path.addArc(tangent1End: CGPoint(x: 22.4, y: 6), tangent2End: CGPoint(x: 98.6, y: 50), radius: 6.5)
        path.addArc(tangent1End: CGPoint(x: 98.6, y: 50), tangent2End: CGPoint(x: 22.4, y: 94), radius: 6.5)
        path.addArc(tangent1End: CGPoint(x: 22.4, y: 94), tangent2End: CGPoint(x: 22.4, y: 6), radius: 6.5)
        path.closeSubpath()
    }

    /// The angle of each slice's lower edge, giving every slice an equal share of the prism.
    private static let edges: [Int: [Double]] = [
        5: [1.2569, 1.1061, 0.9598, 0.8125],
        4: [1.2185, 1.0326, 0.8498],
        3: [1.1557, 0.9111],
    ]

    private static func slice(at index: Int, of count: Int, open: Double) -> Path {
        let edge = edges[count]?[index] ?? closedAngle
        let angle = closedAngle + (edge - closedAngle) * open
        return Path { path in
            path.move(to: pivot)
            path.addLine(to: CGPoint(x: pivot.x - 90, y: pivot.y - reach))
            path.addLine(to: CGPoint(x: pivot.x + reach * cos(angle), y: pivot.y - reach * sin(angle)))
            path.closeSubpath()
        }
    }
}

#if DEBUG
    #Preview("Play Prism") {
        HStack(alignment: .bottom, spacing: 24) {
            ForEach([16, 24, 44, 104, 180], id: \.self) { side in
                PrismediaMark().frame(width: side, height: side)
            }
            PrismediaMark(openness: [1, 0.7, 0.3, 0]).frame(width: 104, height: 104)
        }
        .padding()
        .background(PrismediaColor.room)
        .preferredColorScheme(.dark)
    }
#endif
