import SwiftUI

/// Flat folded slips opening from one point, each casting a soft shadow on the slip behind it.
/// A kind shows its own paper; the neutral sheet opens into the whole prism.
struct PrismediaPaperFan: View {
    let paper: PrismediaPaper
    /// Where the slips meet, as a share of the width along the bottom edge.
    var pivot: CGFloat = 0.5
    /// The sheet the fan opens from and rests on.
    var ground: Color?

    var body: some View {
        Canvas { context, size in
            let rect = CGRect(origin: .zero, size: size)
            let pivotPoint = CGPoint(x: size.width * pivot, y: size.height)
            let ground = ground ?? paper.deep
            let slips = slips
            context.fill(Path(rect), with: .color(ground))
            for index in slips.indices.reversed() {
                fill(
                    PrismediaFold.sheet(leftOf: PrismediaFold.slopes[index + 1], from: pivotPoint, in: rect),
                    with: slips[index], in: &context, size: size
                )
            }
            fill(
                PrismediaFold.sheet(leftOf: PrismediaFold.slopes[0], from: pivotPoint, in: rect),
                with: ground, in: &context, size: size
            )
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var slips: [Color] {
        guard paper.name != nil else { return PrismediaPaper.prism.map(\.bright) }
        return [
            paper.bright,
            paper.mid.mix(with: paper.bright, by: 0.24),
            paper.mid,
            paper.mid.mix(with: paper.deep, by: 0.5),
        ]
    }

    private func fill(_ path: Path, with color: Color, in context: inout GraphicsContext, size: CGSize) {
        var layer = context
        let depth = min(size.width, size.height) * 0.035
        layer.addFilter(.shadow(color: .black.opacity(0.42), radius: min(depth, 14), x: min(depth, 14) * 0.35))
        layer.fill(path, with: .color(color))
    }
}

#if DEBUG
    #Preview("Paper Fans") {
        VStack {
            PrismediaPaperFan(paper: .neutral).frame(height: 180)
            PrismediaPaperFan(paper: .coral).frame(height: 180)
            HStack {
                ForEach([PrismediaPaper.teal, .blue, .violet], id: \.self) {
                    PrismediaPaperFan(paper: $0, pivot: 0.12).aspectRatio(2 / 3, contentMode: .fit)
                }
            }
        }
        .background(PrismediaColor.room)
        .preferredColorScheme(.dark)
    }
#endif
