import SwiftUI

/// How many photos each month has, as one strip whose color gets brighter with more photos.
struct PhotoHeatStrip: View {
    let densities: [Double]

    /// Density with the plain photo color. Below it the color fades into the page, above it the color gets lighter.
    private static let plain = 0.6
    private static let accent = PrismediaColor.entityAccent(for: .image)

    var body: some View {
        Capsule().fill(LinearGradient(stops: stops, startPoint: .top, endPoint: .bottom))
    }

    /// Each month has its color in the middle of its share, and colors blend from one month to the next.
    private var stops: [Gradient.Stop] {
        densities.enumerated().map { index, density in
            Gradient.Stop(
                color: Self.color(density), location: (CGFloat(index) + 0.5) / CGFloat(densities.count))
        }
    }

    private static func color(_ density: Double) -> Color {
        density < plain
            ? PrismediaColor.elevatedContentBackground.mix(with: accent, by: 0.08 + density / plain * 0.92)
            : accent.mix(with: .white, by: (density - plain) / (1 - plain) * 0.45)
    }
}

#if DEBUG
    #Preview("Photo Heat Strip") {
        PhotoHeatStrip(densities: (0..<60).map { 0.5 + 0.5 * sin(Double($0 * $0)) })
            .frame(width: 8)
            .padding()
    }
#endif
