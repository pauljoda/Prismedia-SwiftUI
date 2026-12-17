import SwiftUI

/// Reuse the active playback renderer without its controls, loading or persisting
/// a profile for the sample. Only the parent editor supplies the adjustments.
struct VisualFilterPreviewSurface: View {
    let controller: VideoPlaybackController

    var body: some View {
        Group {
            #if os(tvOS)
                TVPlayerRenderSurface(
                    controller: controller,
                    compatibilityRequest: controller.compatibilityPlaybackRequest
                )
            #else
                VideoPlayerRenderSurface(controller: controller)
            #endif
        }
        .background(.black)
        .allowsHitTesting(false)
    }
}

#if DEBUG
    #Preview("Picture sample") {
        VisualFilterPreviewSurface(controller: VideoPlaybackController(
            videoID: UUID(), service: VideoPlaybackPreviewService(), isVisualPreview: true
        ))
        .aspectRatio(16.0 / 9.0, contentMode: .fit)
    }
#endif
