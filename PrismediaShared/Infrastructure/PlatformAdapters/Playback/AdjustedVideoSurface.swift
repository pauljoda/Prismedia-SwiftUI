import AVFoundation
import SwiftUI

/// Layer a filtered presentation over AVPlayerLayer only while correction is enabled.
/// The original stays attached for PiP, AirPlay and sources that cannot export frames.
@MainActor
struct AdjustedVideoSurface {
    let player: AVPlayer
    let values: VisualAdjustments
    let scaling: VideoScalingMode

    func makeCoordinator() -> AdjustedVideoRenderer {
        AdjustedVideoRenderer(player: player)
    }
}

#if canImport(UIKit)
    extension AdjustedVideoSurface: UIViewRepresentable {
        func makeUIView(context: Context) -> AdjustedVideoLayerView { context.coordinator.view }

        func updateUIView(_ view: AdjustedVideoLayerView, context: Context) {
            context.coordinator.update(values: values, scaling: scaling)
        }

        static func dismantleUIView(_ view: AdjustedVideoLayerView, coordinator: AdjustedVideoRenderer) {
            coordinator.disconnect()
        }
    }
#elseif os(macOS)
    extension AdjustedVideoSurface: NSViewRepresentable {
        func makeNSView(context: Context) -> AdjustedVideoLayerView { context.coordinator.view }

        func updateNSView(_ view: AdjustedVideoLayerView, context: Context) {
            context.coordinator.update(values: values, scaling: scaling)
        }

        static func dismantleNSView(_ view: AdjustedVideoLayerView, coordinator: AdjustedVideoRenderer) {
            coordinator.disconnect()
        }
    }
#endif

extension View {
    @MainActor
    func adjustedPlayback(_ controller: VideoPlaybackController) -> some View {
        overlay {
            let values = controller.visualAdjustments
            if values != .neutral || controller.isVisualPreview || controller.visualFilter.isEditing {
                AdjustedVideoSurface(player: controller.player, values: values, scaling: controller.videoScalingMode)
                    .id(ObjectIdentifier(controller))
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
    }

    /// VLC has its own adjust filter but does not expose white balance.
    func compatibilityWarmth(_ warmth: Double) -> some View {
        overlay {
            if warmth != 0 {
                (warmth > 0 ? Color.orange : Color.blue)
                    .opacity(abs(warmth) / 800)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
    }
}

#if DEBUG
    #Preview("Filtered video surface") {
        AdjustedVideoSurface(player: AVPlayer(), values: .init(shadows: 40), scaling: .fit)
    }
#endif
