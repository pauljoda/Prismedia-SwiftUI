import SwiftUI

extension VisualAdjustments {
    var gamma: Double { pow(2, -shadows / 100) }
    var brightnessScale: Double { 1 + brightness / 100 }
    var contrastScale: Double { 1 + contrast / 100 }
    var saturationScale: Double { 1 + saturation / 100 }
    var redScale: Double { 1 + warmth / 500 }
    var blueScale: Double { 1 - warmth / 500 }
}

extension View {
    /// Apply to the image layer before gestures and overlays. The screen/multiply
    /// blends lift or deepen midtones while preserving both endpoints.
    @ViewBuilder
    func visualAdjustments(_ values: VisualAdjustments) -> some View {
        if values == .neutral {
            self
        } else {
            adjustedImage(values)
        }
    }

    private func adjustedImage(_ values: VisualAdjustments) -> some View {
        self
            .overlay {
                if values.shadows != 0 {
                    self
                        .blendMode(values.shadows > 0 ? .screen : .multiply)
                        .opacity(abs(values.shadows) / 100)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .compositingGroup()
            .contrast(values.brightnessScale)
            .brightness((values.brightnessScale - 1) / 2)
            .contrast(values.contrastScale)
            .saturation(values.saturationScale)
            .colorMultiply(Color(.sRGB, red: values.redScale, green: 1, blue: values.blueScale))
            .hueRotation(.degrees(values.hue))
    }
}
