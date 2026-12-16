import SwiftUI

/// Measure both halves using the wider action. Changing Listen to Pause must
/// not persuade ViewThatFits to squeeze a long reading label into half a row.
struct BookFormatButtonRow: Layout {
    private let spacing = PrismediaSpacing.small

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let ideal = subviews.map { $0.sizeThatFits(.unspecified) }
        let buttonWidth = ideal.map(\.width).max() ?? 0
        let width = proposal.width ?? (2 * buttonWidth + spacing)
        return CGSize(width: width, height: ideal.map(\.height).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let width = max(0, (bounds.width - spacing) / 2)
        for (index, button) in subviews.enumerated() {
            let x = bounds.minX + CGFloat(index) * (width + spacing)
            button.place(
                at: CGPoint(x: x, y: bounds.midY),
                anchor: .leading,
                proposal: ProposedViewSize(width: width, height: bounds.height)
            )
        }
    }
}
