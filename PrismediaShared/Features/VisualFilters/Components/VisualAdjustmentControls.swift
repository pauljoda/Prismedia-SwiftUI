import SwiftUI

/// The parent preview, still viewer and live player share the same scales and reset gestures.
struct VisualAdjustmentControls: View {
    @Binding var values: VisualAdjustments

    var body: some View {
        VStack(alignment: .leading, spacing: PrismediaSpacing.small) {
            Label("Light", systemImage: "sun.max").font(.headline)
            channel("Shadows", $values.shadows, PrismediaPictureRamp.shadows)
            channel("Brightness", $values.brightness, PrismediaPictureRamp.brightness)
            channel("Contrast", $values.contrast, PrismediaPictureRamp.contrast)
            Divider().padding(.vertical, PrismediaSpacing.small)
            Label("Color", systemImage: "circle.lefthalf.filled").font(.headline)
            channel("Saturation", $values.saturation, PrismediaPictureRamp.saturation)
            channel("Warmth", $values.warmth, PrismediaPictureRamp.warmth)
            channel("Hue", $values.hue, PrismediaPictureRamp.hue, limit: 180)
        }
        .font(.subheadline)
        #if os(tvOS)
            .controlSize(.small)
        #endif
    }

    private func channel(_ title: String, _ value: Binding<Double>, _ colors: [Color], limit: Double = 100) -> some View {
        let number = Int(value.wrappedValue)
        let label = (number > 0 ? "+" : "") + String(number) + (limit == 180 ? "°" : "")
        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(title).foregroundStyle(.secondary)
                Spacer()
                Button {
                    value.wrappedValue = 0
                } label: {
                    HStack(spacing: PrismediaSpacing.extraSmall) {
                        if number != 0 { Image(systemName: "arrow.uturn.backward") }
                        Text(label).monospacedDigit()
                    }
                }
                .buttonStyle(.plain)
                .font(.caption)
                .disabled(number == 0)
                .accessibilityLabel("Reset \(title)")
                .accessibilityValue(label)
            }
            HStack {
                #if os(tvOS)
                    Button("Decrease \(title)", systemImage: "minus") {
                        value.wrappedValue = max(-limit, value.wrappedValue - 5)
                    }.labelStyle(.iconOnly)
                #endif
                VisualAdjustmentTrack(title: title, value: value, colors: colors, limit: limit)
                #if os(tvOS)
                    Button("Increase \(title)", systemImage: "plus") {
                        value.wrappedValue = min(limit, value.wrappedValue + 5)
                    }.labelStyle(.iconOnly)
                #endif
            }
        }
    }
}

#Preview("Picture adjustments") {
    @Previewable @State var values = VisualAdjustments(shadows: 40, saturation: -30)
    VisualAdjustmentControls(values: $values)
        .padding()
        .preferredColorScheme(.dark)
}
