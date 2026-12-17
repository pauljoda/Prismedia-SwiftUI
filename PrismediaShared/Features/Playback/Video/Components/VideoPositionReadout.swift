import SwiftUI

/// Keep the playback clocks together, stacking them when controls need more room.
struct VideoPositionReadout: View {
    let currentTime: Double
    let duration: Double

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: PrismediaSpacing.small) {
                elapsed
                Text("·").foregroundStyle(.secondary)
                remaining
            }
            VStack(alignment: .leading, spacing: PrismediaSpacing.extraExtraSmall) {
                elapsed
                remaining
            }
        }
        .font(.caption.monospacedDigit().weight(.semibold))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(VideoPlaybackTimelineAccessibility.value(currentTime: currentTime, duration: duration))
    }

    private var elapsed: some View {
        Text(VideoPlaybackPresentation.clockTime(currentTime))
            .foregroundStyle(PrismediaColor.onMedia)
    }

    private var remaining: some View {
        Text("−\(VideoPlaybackPresentation.clockTime(max(0, duration - currentTime)))")
            .foregroundStyle(PrismediaColor.onMedia.opacity(0.74))
    }
}

#if DEBUG
    #Preview("Elapsed and remaining") {
        VideoPositionReadout(currentTime: 515, duration: 8_274)
            .padding()
            .background(Color.black)
    }
#endif
