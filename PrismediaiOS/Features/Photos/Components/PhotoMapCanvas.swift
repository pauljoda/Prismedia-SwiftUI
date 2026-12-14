#if os(iOS)
    import MapKit
    import SwiftUI

    /// Apple’s map with one marker for each place and a line for each trip.
    struct PhotoMapCanvas: View {
        @Environment(PrismediaAppEnvironment.self) private var environment
        @State private var position = MapCameraPosition.rect(.world)
        @State private var camera: MapCamera?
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
        /// Called with what is on screen and its zoom level when the map came to rest.
        let onSettle: (MapCamera, MKMapRect, Int) -> Void

        private static let markerSize: CGFloat = 50
        /// Space kept around a place that is brought into view.
        private static let margin: CGFloat = 48
        /// Least width of an area that is brought into view, in meters. It can be a single spot.
        private static let leastWidth = 1_500.0

        var body: some View {
            GeometryReader { geometry in
                MapReader { map in
                    Map(position: $position, interactionModes: [.pan, .zoom]) {
                        ForEach(trips) { trip in
                            let line = trip.stops.map(\.coordinate)
                            MapPolyline(coordinates: line, contourStyle: .geodesic)
                                .stroke(.black.opacity(0.6), lineWidth: 6)
                            MapPolyline(coordinates: line, contourStyle: .geodesic)
                                .stroke(PrismediaColor.materialSpectrumBlue, lineWidth: 2.5)
                        }
                        ForEach(places) { place in
                            Annotation(place.title, coordinate: place.coordinate) {
                                Button {
                                    onSelect(place)
                                } label: {
                                    PhotoMapMarker(
                                        place: place, isSelected: selected.map(place.overlaps) ?? false,
                                        size: Self.markerSize)
                                }
                                .buttonStyle(.plain)
                                // MapKit shows markers outside of this view, where they would not find it.
                                .environment(environment)
                            }
                        }
                    }
                    .mapStyle(.standard(elevation: .flat, emphasis: .muted, pointsOfInterest: .excludingAll))
                    .mapControlVisibility(.hidden)
                    .safeAreaPadding(covered)
                    .onTapGesture { onSelect(nil) }
                    .onMapCameraChange(frequency: .onEnd) { context in
                        camera = context.camera
                        onSettle(context.camera, context.rect, zoom(of: context.rect, in: geometry.size))
                    }
                    .onChange(of: position.positionedByUser) { if position.positionedByUser { onTouch() } }
                    .onChange(of: move, initial: true) { follow(map, in: geometry.size) }
                }
            }
            .ignoresSafeArea()
        }

        /// How often the world was doubled in size, starting from 512 points. The server tells places apart by it.
        private func zoom(of visible: MKMapRect, in size: CGSize) -> Int {
            let world = size.width * MKMapRect.world.width / max(1, visible.width)
            return max(0, Int((log2(world / 512) + 0.3).rounded(.down)))
        }

        private func follow(_ map: MapProxy, in size: CGSize) {
            guard let move, let target = target(of: move, on: map, in: size) else { return }
            withAnimation(move.isAnimated ? .smooth(duration: 0.5) : nil) { position = target }
        }

        private func target(of move: PhotoMapMove, on map: MapProxy, in size: CGSize) -> MapCameraPosition? {
            switch move.target {
            case .area(let area, let places):
                var rect = area.mapRect
                let room = MKMapSize(
                    width: largestPart(size.width - covered.leading - covered.trailing, in: size),
                    height: largestPart(size.height - covered.top - covered.bottom, in: size))
                if rect.width > room.width || rect.height > room.height,
                    let part = MKMapRect(around: places, within: room)
                {
                    rect = part
                }
                let least = Self.leastWidth * MKMapPointsPerMeterAtLatitude((area.south + area.north) / 2)
                let width = max(rect.width, least)
                let height = max(rect.height, least)
                // There is more room below, where the names of places are.
                return .rect(
                    MKMapRect(
                        x: rect.midX - width * 0.6, y: rect.midY - height * 0.6, width: width * 1.2,
                        height: height * 1.3))
            case .camera(let camera):
                return .camera(camera)
            case .place(let place):
                return reveal(place, on: map, in: size)
            }
        }

        /// How much of the map can be seen along a length of the screen, less the space kept around it. Apple’s map
        /// stops zooming out when the world is about twice as long as the longer side of the screen.
        private func largestPart(_ length: CGFloat, in size: CGSize) -> Double {
            MKMapRect.world.width * length / (2 * max(size.width, size.height)) / 1.3
        }

        /// Moves the map just far enough that a place is not behind other controls.
        private func reveal(_ place: PhotoMapPlace, on map: MapProxy, in size: CGSize) -> MapCameraPosition? {
            guard let camera, let spot = map.convert(place.coordinate, to: .local),
                let center = map.convert(camera.centerCoordinate, to: .local)
            else { return nil }
            let free = CGRect(
                x: covered.leading, y: covered.top, width: size.width - covered.leading - covered.trailing,
                height: size.height - covered.top - covered.bottom
            ).insetBy(dx: Self.margin, dy: Self.margin)
            guard !free.isEmpty, !free.contains(spot) else { return nil }
            let target = CGPoint(
                x: center.x + spot.x - min(free.maxX, max(free.minX, spot.x)),
                y: center.y + spot.y - min(free.maxY, max(free.minY, spot.y)))
            return map.convert(target, from: .local).map {
                .camera(MapCamera(centerCoordinate: $0, distance: camera.distance))
            }
        }
    }
#endif
