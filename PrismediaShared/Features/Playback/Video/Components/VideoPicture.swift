import SwiftUI

/// Keep the same AVPlayer or compatibility surface attached throughout a turn.
/// Subtitles, transport controls and gesture regions stay upright outside this layer.
struct VideoPicture<Content: View>: View {
    let rotation: VideoPictureRotation
    @ViewBuilder let content: () -> Content

    var body: some View {
        GeometryReader { viewport in
            let canvas = rotation.canvas(in: viewport.size)
            content()
                .frame(width: canvas.width, height: canvas.height)
                .rotationEffect(.degrees(Double(rotation.degrees)))
                .position(x: viewport.size.width / 2, y: viewport.size.height / 2)
        }
        .clipped()
        .allowsHitTesting(false)
    }
}

#if DEBUG
    #Preview("Rotate video only") {
        @Previewable @State var rotation = VideoPictureRotation()
        VideoPicture(rotation: rotation) {
            ZStack(alignment: .bottom) {
                Color.black
                Text("Picture").foregroundStyle(PrismediaColor.onMedia).padding()
            }
        }
        .overlay(alignment: .topTrailing) {
            Button("Rotate Video", systemImage: "rotate.right") { rotation.turnClockwise() }
        }
    }
#endif
