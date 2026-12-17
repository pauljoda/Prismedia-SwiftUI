import SwiftUI

/// A signed picture scale. The mid-point tick marks neutral and the ring reveals the color underneath.
struct VisualAdjustmentTrack: View {
    let title: String
    @Binding var value: Double
    let colors: [Color]
    let limit: Double

    var body: some View {
        #if os(macOS)
            Slider(value: $value, in: -limit...limit, step: 1) { Text(title) }
                .labelsHidden()
                .tint(LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing))
        #else
            GeometryReader { proxy in
                let radius: CGFloat = 10
                let width = max(1, proxy.size.width - radius * 2)
                ZStack {
                    Rectangle().fill(.secondary).frame(width: 1, height: 17)
                    RoundedRectangle(cornerRadius: PrismediaRadius.badge)
                        .fill(LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing))
                        .frame(width: width, height: 7)
                    Circle().strokeBorder(PrismediaColor.onMedia, lineWidth: 4)
                        .shadow(color: PrismediaColor.background, radius: 2)
                        .frame(width: radius * 2, height: radius * 2)
                        .offset(x: width * CGFloat(value / limit) / 2)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
                #if os(iOS)
                    .onTapGesture { point in set(point.x - radius, width: width) }
                    .simultaneousGesture(
                        DragGesture(minimumDistance: 5)
                            .onChanged { drag in
                                if abs(drag.translation.width) > abs(drag.translation.height) {
                                    set(drag.location.x - radius, width: width)
                                }
                            }
                    )
                #endif
            }
            .frame(height: 44)
            #if os(iOS)
                .accessibilityRepresentation {
                    Slider(value: $value, in: -limit...limit, step: 1) { Text(title) }
                        .accessibilityValue(value.formatted())
                }
            #endif
        #endif
    }

    private func set(_ x: CGFloat, width: CGFloat) {
        value = min(limit, max(-limit, (Double(x / width) * 2 - 1) * limit)).rounded()
    }
}

#Preview {
    @Previewable @State var amount = 38.0
    VisualAdjustmentTrack(title: "Warmth", value: $amount, colors: PrismediaPictureRamp.warmth, limit: 100)
}
