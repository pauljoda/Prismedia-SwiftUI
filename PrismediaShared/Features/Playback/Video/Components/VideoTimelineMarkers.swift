import SwiftUI

/// Non-interactive notches in the track. The marker menu provides named, accessible jumps.
struct VideoTimelineMarkers: View {
    let markers: [EntityMarker]
    let duration: Double

    var body: some View {
        Canvas { context, size in
            guard duration.isFinite, duration > 0 else { return }
            let tick = size.height / 2
            var path = Path()
            for marker in markers where marker.seconds > 0 && marker.seconds < duration {
                let center = size.width * CGFloat(marker.seconds / duration)
                path.addRect(CGRect(x: center - tick / 2, y: 0, width: tick, height: size.height))
            }
            context.fill(path, with: .color(PrismediaColor.background.opacity(0.85)))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

#if DEBUG
    #Preview("Timeline markers") {
        let sample = Data(#"[{"id":"1","title":"Overture","seconds":25},{"id":"2","title":"Finale","seconds":80}]"#.utf8)
        let markers = (try? JSONDecoder().decode([EntityMarker].self, from: sample)) ?? []
        Capsule().fill(PrismediaColor.onMedia)
            .overlay { VideoTimelineMarkers(markers: markers, duration: 100) }
            .frame(height: 6)
            .padding()
            .background(Color.black)
    }
#endif
