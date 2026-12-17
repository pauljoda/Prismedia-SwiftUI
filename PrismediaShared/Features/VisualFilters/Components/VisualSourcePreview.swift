import SwiftUI

/// Each preview owns its media transport. Playing and seeking never contribute to viewing history.
struct VisualSourcePreview: View {
    let id: UUID
    let controller: VideoPlaybackController?
    let images: (any EntityImageSourceLoading)?
    let adjustments: VisualAdjustments
    @State private var image: Image?
    @State private var failed = false

    var body: some View {
        VStack(spacing: PrismediaSpacing.small) {
            ZStack {
                Color.black
                if failed || controller?.errorMessage != nil {
                    Label("Preview unavailable", systemImage: "exclamationmark.triangle")
                } else if let controller {
                    VisualFilterPreviewSurface(controller: controller)
                    if controller.isLoading { ProgressView() }
                } else if let image {
                    image.resizable().scaledToFit().visualAdjustments(adjustments)
                } else {
                    ProgressView()
                }
            }
            .aspectRatio(16.0 / 9, contentMode: .fit)
            if let controller {
                HStack {
                    Button {
                        controller.togglePlayback()
                    } label: {
                        Label(controller.isPlaying ? "Pause" : "Play", systemImage: controller.isPlaying ? "pause.fill" : "play.fill")
                            .labelStyle(.iconOnly)
                    }
                    #if os(tvOS)
                        Button("−30s") { controller.seek(to: max(0, controller.currentTime - 30)) }
                        ProgressView(value: fraction(controller))
                        Button("+30s") { controller.seek(to: min(controller.duration, controller.currentTime + 30)) }
                    #else
                        Slider(value: Binding(
                            get: { fraction(controller) },
                            set: { controller.seek(to: $0 * controller.duration) }
                        )) { Text("Preview position") }
                        .labelsHidden()
                        .disabled(controller.duration <= 0)
                    #endif
                    Text(Duration.seconds(controller.currentTime).formatted(.time(pattern: .minuteSecond)))
                        .monospacedDigit().font(.caption)
                }
                .padding(.horizontal)
            }
        }
        .task(id: id) {
            failed = false
            if let images {
                do {
                    let data = try await images.loadEntitySourceData(id: id)
                    let cgImage = await Task.detached(priority: .userInitiated) {
                        EntityImageStillDecoder.decode(data: data, maximumPixelSize: 2560)
                    }.value
                    try Task.checkCancellation()
                    guard let cgImage else { throw URLError(.cannotDecodeContentData) }
                    image = Image(decorative: cgImage, scale: 1)
                } catch {
                    if !Task.isCancelled { failed = true }
                }
            }
        }
    }

    private func fraction(_ player: VideoPlaybackController) -> Double {
        player.duration > 0 ? max(0, min(1, player.currentTime / player.duration)) : 0
    }
}

#Preview {
    VisualSourcePreview(id: UUID(), controller: nil, images: nil, adjustments: .neutral)
}
