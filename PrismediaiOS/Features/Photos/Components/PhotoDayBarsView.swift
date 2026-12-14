import SwiftUI

/// When photos were taken, as bars. Sliding over them chooses their days.
struct PhotoDayBarsView: View {
    @State private var width: CGFloat = 0
    @State private var chosenBefore: PhotoDayRange?
    let days: [PhotoMapOverview.Day]
    /// The years to show, which stay the same while other days are chosen.
    let years: PhotoDayRange?
    @Binding var chosen: PhotoDayRange?

    private static let height: CGFloat = 64
    /// Room for a bar and the space beside it.
    private static let barWidth: CGFloat = 7

    var body: some View {
        // Asks for at least one bar, so that the height is right before the width is known.
        let bars = PhotoDayBars(days, chosen: years, most: max(1, Int(width / Self.barWidth)))
        VStack(spacing: PrismediaSpacing.extraSmall) {
            Canvas { context, size in
                if let bars { draw(bars, in: context, size) }
            }
            .frame(height: Self.height)
            .contentShape(.rect)
            .gesture(
                DragGesture(minimumDistance: 0).onChanged { value in
                    guard let bars, width > 0 else { return }
                    chosen = bars.days(from: value.startLocation.x / width, to: value.location.x / width)
                })
            Color.clear
                .frame(height: 14)
                .overlay(alignment: .topLeading) {
                    ForEach(bars?.labels(most: max(1, Int(width / 40))) ?? [], id: \.self) { label in
                        Text(label.text)
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(PrismediaColor.textSecondary)
                            .fixedSize()
                            .offset(x: label.start * width)
                    }
                }
        }
        .onGeometryChange(for: CGFloat.self, of: \.size.width) { width = $0 }
        .sensoryFeedback(.selection, trigger: chosen)
        // The dates can also be chosen one by one, which says more than the bars do.
        .accessibilityHidden(true)
    }

    private func draw(_ bars: PhotoDayBars, in context: GraphicsContext, _ size: CGSize) {
        if let chosen {
            let portion = bars.portion(of: chosen)
            let window = CGRect(
                x: portion.lowerBound * size.width, y: 0,
                width: max(3, (portion.upperBound - portion.lowerBound) * size.width), height: size.height)
            context.fill(
                Path(roundedRect: window, cornerRadius: PrismediaRadius.badge), with: .color(PrismediaColor.controlFill)
            )
        }
        let most = Double(max(1, bars.bars.map(\.count).max() ?? 1))
        let width = size.width / CGFloat(bars.bars.count)
        for (index, bar) in bars.bars.enumerated() where bar.count > 0 {
            // Makes a single photo visible beside hundreds.
            let height = size.height * (0.12 + 0.88 * (Double(bar.count) / most).squareRoot())
            let frame = CGRect(
                x: CGFloat(index) * width + 1, y: size.height - height, width: max(1, width - 2), height: height)
            let isChosen = chosen.map { bar.days.last >= $0.first && bar.days.first <= $0.last } ?? true
            context.fill(
                Path(roundedRect: frame, cornerRadius: min(2, frame.width / 2)),
                with: .color(PrismediaColor.accent.opacity(isChosen ? 1 : 0.35)))
        }
    }
}

#if DEBUG && os(iOS)
    #Preview("Photo Day Bars") {
        @Previewable @State var chosen: PhotoDayRange?
        PhotosPreview { _ in
            PhotoDayBarsView(
                days: (1...40).map {
                    .init(date: LocalDay(year: 2024 + $0 % 3, month: 1 + $0 % 12, day: 5), count: $0 * $0)
                }
                .sorted { $0.date < $1.date },
                years: nil, chosen: $chosen
            )
            .padding()
        }
    }
#endif
