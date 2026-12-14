#if os(iOS)
    import SwiftUI

    /// The map with one marker for each place and a line for each trip.
    ///
    /// Everything on it comes from the person's own server, so nobody else learns which places are looked at.
    struct PhotoMapCanvas<Marker: View>: UIViewRepresentable {
        let service: any PhotoMapLoading
        let places: [PhotoMapPlace]
        let selected: PhotoMapPlace?
        let trips: [PhotoTrip]
        /// What other controls cover at each side. Places are brought into view beside them.
        let covered: EdgeInsets
        /// Where to go next. Each one is only followed once.
        let move: PhotoMapMove?
        let onSelect: (PhotoMapPlace?) -> Void
        /// Called when the person moves the map.
        let onTouch: () -> Void
        let onSettle: (PhotoMapCamera, CGSize) -> Void
        @ViewBuilder let marker: (PhotoMapPlace, Bool) -> Marker

        final class Coordinator {
            var move: PhotoMapMove?
            var trips: [PhotoTrip] = []
        }

        func makeCoordinator() -> Coordinator { Coordinator() }

        func makeUIView(context: Context) -> PhotoMapCanvasView { PhotoMapCanvasView(service: service) }

        func updateUIView(_ view: PhotoMapCanvasView, context: Context) {
            view.onSelect = onSelect
            view.onTouch = onTouch
            view.onSettle = onSettle
            view.covered = UIEdgeInsets(
                top: covered.top, left: covered.leading, bottom: covered.bottom, right: covered.trailing)
            view.show(places, selected: selected) { place, isSelected in
                UIHostingConfiguration { marker(place, isSelected) }.margins(.all, 0)
            }
            if context.coordinator.trips != trips {
                context.coordinator.trips = trips
                view.show(trips)
            }
            if let move, move != context.coordinator.move {
                context.coordinator.move = move
                guard move.isAnimated else { return follow(move, in: view) }
                // What was just chosen can bring controls with it, which have to be there to know their room.
                Task {
                    try? await Task.sleep(for: .milliseconds(60))
                    if context.coordinator.move == move { follow(move, in: view) }
                }
            }
        }

        private func follow(_ move: PhotoMapMove, in view: PhotoMapCanvasView) {
            switch move.target {
            case .area(let area): view.show(area, isAnimated: move.isAnimated)
            case .camera(let camera): view.restore(camera)
            case .place(let place): view.reveal(place)
            }
        }
    }
#endif
