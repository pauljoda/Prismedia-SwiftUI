import SwiftUI

/// Soft prism light that turns slowly behind the assistant's mark. Decorative and still under
/// Reduce Motion.
struct AssistantSpectrumGlow: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 20, paused: reduceMotion)) { context in
            let turn = reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 24) / 24 * 360
            Circle()
                .fill(AngularGradient(colors: PrismediaColor.materialSpectrum + [PrismediaColor.materialSpectrumRed], center: .center))
                .rotationEffect(.degrees(turn))
                .frame(width: 190, height: 190)
                .blur(radius: 44)
                .opacity(0.6)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

#if DEBUG
    #Preview("Glow") {
        AssistantSpectrumGlow().frame(width: 300, height: 300).background(.black)
    }
#endif
