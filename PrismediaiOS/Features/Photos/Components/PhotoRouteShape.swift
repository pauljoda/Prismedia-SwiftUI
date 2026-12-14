import SwiftUI

/// The route of a trip drawn small, without a map.
struct PhotoRouteShape: View {
    let stops: [PhotoTrip.Stop]

    var body: some View {
        Canvas { context, size in
            let points = PhotoRoute.points(stops, in: size, margin: 22)
            var line = Path()
            line.addLines(points)
            context.stroke(
                line, with: .color(PrismediaColor.materialSpectrumBlue),
                style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
            for point in points {
                let dot = CGRect(x: point.x - 4, y: point.y - 4, width: 8, height: 8)
                context.fill(Path(ellipseIn: dot), with: .color(PrismediaColor.onMedia))
            }
        }
        .accessibilityHidden(true)
    }
}

#if DEBUG && os(iOS)
    #Preview("Photo Route") {
        PhotosPreview { _ in
            PhotoRouteShape(stops: PhotosPreviewLibrary.trips[0].stops).frame(width: 160, height: 160)
        }
    }
#endif
