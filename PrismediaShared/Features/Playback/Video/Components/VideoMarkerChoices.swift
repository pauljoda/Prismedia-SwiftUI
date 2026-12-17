import SwiftUI

/// The same ordered jumps in the handheld, tabletop and TV playback menus.
struct VideoMarkerChoices: View {
    let controller: VideoPlaybackController
    let onSelection: () -> Void

    var body: some View {
        ForEach(controller.markers, id: \.id) { marker in
            Button {
                controller.seek(to: marker.seconds)
                onSelection()
            } label: {
                Text("\(VideoPlaybackPresentation.clockTime(marker.seconds))  \(marker.title)")
            }
            .disabled(controller.duration > 0 && marker.seconds > controller.duration)
            .accessibilityIdentifier("video-player.marker.\(marker.id)")
        }
    }
}

#if DEBUG
    #Preview("Marker menu") {
        let controller = VideoPlaybackController(videoID: UUID(), service: VideoPlaybackPreviewService())
        Menu("Markers", systemImage: "bookmark") {
            VideoMarkerChoices(controller: controller, onSelection: {})
        }
    }
#endif
