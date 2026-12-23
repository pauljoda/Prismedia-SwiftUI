import SwiftUI

/// Flat sheets fanned across a whole surface, each casting a soft shadow on the sheet behind it.
/// A kind shows its own paper; the neutral sheet opens into the whole prism.
struct PrismediaPaperFan: View {
    let paper: PrismediaPaper
    /// Where the first sheet's edge meets the bottom, as a share of the width. The rest fill what is left.
    var start: CGFloat = -0.12
    /// The sheet the fan opens from.
    var ground: Color?

    var body: some View {
        Canvas { context, size in
            let rect = CGRect(origin: .zero, size: size)
            let tones = [ground ?? paper.deep] + slips
            let folds = PrismediaFold.stack(of: tones.count - 1)
            context.fill(Path(rect), with: .color(tones[tones.count - 1]))
            for index in folds.indices.reversed() {
                let foot = size.width * (start + (Self.end - start) * folds[index].turn)
                fill(folds[index].sheet(at: foot, in: rect), with: tones[index], in: &context, size: size)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private static let end: CGFloat = 0.92
    private static let slipCount = 8

    private var slips: [Color] {
        guard paper.name != nil else { return PrismediaPaper.prism.map(\.bright) }
        return (0..<Self.slipCount).map { index in
            let brightness = pow(1 - Double(index) / Double(Self.slipCount - 1), 1.3)
            return brightness < 0.5
                ? paper.deep.mix(with: paper.mid, by: brightness * 2)
                : paper.mid.mix(with: paper.bright, by: brightness * 2 - 1)
        }
    }

    private func fill(_ path: Path, with color: Color, in context: inout GraphicsContext, size: CGSize) {
        var layer = context
        let depth = min(min(size.width, size.height) * 0.03, 12)
        layer.addFilter(.shadow(color: .black.opacity(0.42), radius: depth, x: depth * 0.35))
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
                    PrismediaPaperFan(paper: $0).aspectRatio(2 / 3, contentMode: .fit)
                }
            }
        }
        .background(PrismediaColor.room)
        .preferredColorScheme(.dark)
    }
#endif
