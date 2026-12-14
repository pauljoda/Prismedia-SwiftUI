#if os(iOS)
    import SwiftUI
    import UIKit

    /// A map that is dragged and pinched like any other. A scroll view over it feels the fingers; everything
    /// else follows where that scroll view is.
    final class PhotoMapCanvasView: UIView, UIScrollViewDelegate {
        private struct Marker {
            let view: UIView & UIContentView
            var place: PhotoMapPlace
            var isSelected: Bool
        }

        /// Called with the marker that was tapped, or nil for the map beside all of them.
        var onSelect: (PhotoMapPlace?) -> Void = { _ in }
        /// Called when the map came to rest.
        var onTouch: () -> Void = {}
        var onSettle: (PhotoMapCamera, CGSize) -> Void = { _, _ in }
        /// What other controls cover at each side.
        var covered = UIEdgeInsets.zero {
            didSet {
                guard covered != oldValue, laidOutSize != .zero else { return }
                camera.focus = focus
                follow()
            }
        }

        private(set) var camera = PhotoMapCamera(center: PhotoMapPoint(latitude: 20, longitude: 0), zoom: 0)
        private let tiles: PhotoMapTileStore
        private let backdrop: PhotoMapBackdrop
        private let names = PhotoMapNameLayers()
        private let routes = PhotoMapRouteLayers()
        private let markersView = UIView()
        private let scrollView = UIScrollView()
        private let world = UIView()
        private var markers: [String: Marker] = [:]
        private var laidOutSize = CGSize.zero
        /// Whether the scroll view is being moved by code.
        private var isSyncing = false
        private var animation: (from: PhotoMapCamera, to: PhotoMapCamera, start: CFTimeInterval, duration: Double)?
        private var displayLink: CADisplayLink?
        private var settling: Task<Void, Never>?
        /// Where the map was when the names were last given their room.
        private var namesCamera: PhotoMapCamera?
        private var pendingArea: PhotoArea?

        static let markerSize: CGFloat = 50
        static let zooms = -1.0...17.0
        /// Closest the map goes by itself. Without streets, anything closer would show an empty surface.
        private static let closestFit = 11.0
        /// Space kept around an area that is brought into view, wider at the sides for the names of places.
        private static let margins = CGSize(width: 72, height: 48)
        /// Worlds side by side, so that going around it never ends.
        private static let worlds = 9.0
        private static let middleWorld = 4.0

        init(service: any PhotoMapLoading) {
            tiles = PhotoMapTileStore(service: service)
            backdrop = PhotoMapBackdrop(tiles: tiles)
            super.init(frame: .zero)
            clipsToBounds = true
            backgroundColor = UIColor(cgColor: PhotoMapPalette.sea)
            for layer in [backdrop.layer, routes.layer, names.layer] { self.layer.addSublayer(layer) }
            markersView.isUserInteractionEnabled = false
            addSubview(markersView)

            scrollView.delegate = self
            scrollView.contentInsetAdjustmentBehavior = .never
            scrollView.showsHorizontalScrollIndicator = false
            scrollView.showsVerticalScrollIndicator = false
            scrollView.scrollsToTop = false
            scrollView.bouncesZoom = false
            // The map reaches under the bars without fading out below them.
            for edge in [scrollView.topEdgeEffect, scrollView.bottomEdgeEffect] { edge.isHidden = true }
            scrollView.minimumZoomScale = exp2(Self.zooms.lowerBound)
            scrollView.maximumZoomScale = exp2(Self.zooms.upperBound)
            world.frame = CGRect(
                x: 0, y: 0, width: Self.worlds * PhotoMapCamera.tileSize, height: PhotoMapCamera.tileSize)
            scrollView.addSubview(world)
            scrollView.contentSize = world.frame.size
            addSubview(scrollView)

            scrollView.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tapped)))
            let zoomIn = UITapGestureRecognizer(target: self, action: #selector(zoomedIn))
            zoomIn.numberOfTapsRequired = 2
            scrollView.addGestureRecognizer(zoomIn)
            let zoomOut = UITapGestureRecognizer(target: self, action: #selector(zoomedOut))
            zoomOut.numberOfTouchesRequired = 2
            scrollView.addGestureRecognizer(zoomOut)

            backdrop.onDraw = { [weak self] in self?.showBackdrop() }
            tiles.onLoad = { [weak self] in
                self?.backdrop.isOutdated = true
                self?.showBackdrop()
                self?.placeNames()
            }
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("Not used from a storyboard") }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            // The link keeps its target, so it only lives as long as it moves something.
            if window == nil { stopAnimation() }
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            guard laidOutSize != bounds.size, bounds.width > 0, bounds.height > 0 else { return }
            laidOutSize = bounds.size
            markersView.frame = bounds
            scrollView.frame = bounds
            // Lets every spot of the world get to the middle of the screen.
            scrollView.contentInset = UIEdgeInsets(
                top: bounds.height / 2, left: 0, bottom: bounds.height / 2, right: 0)
            if let area = pendingArea {
                pendingArea = nil
                show(area, isAnimated: false)
            } else {
                move(to: camera)
            }
        }

        // MARK: - Moving

        /// Brings a whole area into view.
        func show(_ area: PhotoArea, isAnimated: Bool) {
            guard laidOutSize != .zero else {
                pendingArea = area
                return
            }
            let target = PhotoMapCamera(
                fitting: area, in: freeFrame, of: bounds.size, zooms: Self.zooms.lowerBound...Self.closestFit)
            isAnimated ? animate(to: target) : move(to: target)
        }

        func restore(_ camera: PhotoMapCamera) {
            if laidOutSize == .zero { self.camera = camera } else { move(to: camera) }
        }

        /// Moves the map just far enough that a place is not behind other controls.
        func reveal(_ place: PhotoMapPlace) {
            let position = camera.position(of: place.point, in: bounds.size)
            let frame = freeFrame
            let x = position.x - min(frame.maxX, max(frame.minX, position.x))
            let y = position.y - min(frame.maxY, max(frame.minY, position.y))
            guard x != 0 || y != 0 else { return }
            var target = camera
            target.center.x += x / camera.worldSize
            target.center.y += y / camera.worldSize
            animate(to: target)
        }

        private var focus: Double { freeFrame.midX - bounds.midX }

        /// Where places are beside the controls and not against the edge.
        private var freeFrame: CGRect {
            func around(
                _ start: CGFloat, _ end: CGFloat, _ space: CGFloat, _ margin: CGFloat
            ) -> (start: CGFloat, length: CGFloat) {
                let free = space - start - end
                // With hardly any room left, the map is better used as a whole.
                guard free > margin else { return (space / 4, space / 2) }
                let margin = min(margin, free / 4)
                return (start + margin, free - 2 * margin)
            }
            let (x, width) = around(covered.left, covered.right, bounds.width, Self.margins.width)
            let (y, height) = around(covered.top, covered.bottom, bounds.height, Self.margins.height)
            return CGRect(x: x, y: y, width: width, height: height)
        }

        private func move(to camera: PhotoMapCamera) {
            isSyncing = true
            scrollView.setZoomScale(exp2(camera.zoom), animated: false)
            let center = camera.center
            let x = center.x - center.x.rounded(.down) + Self.middleWorld
            scrollView.setContentOffset(
                CGPoint(x: x * camera.worldSize - bounds.width / 2, y: center.y * camera.worldSize - bounds.height / 2),
                animated: false)
            isSyncing = false
            readCamera()
        }

        private func readCamera() {
            let size = PhotoMapCamera.tileSize * scrollView.zoomScale
            let x = (scrollView.contentOffset.x + bounds.width / 2) / size - Self.middleWorld
            camera = PhotoMapCamera(
                center: PhotoMapPoint(
                    x: x - x.rounded(.down), y: (scrollView.contentOffset.y + bounds.height / 2) / size),
                zoom: log2(scrollView.zoomScale))
            camera.focus = focus
            // Back to the middle world, where it looks the same. Not under two fingers, which hold on to a spot.
            if x.rounded(.down) != 0, !scrollView.isZooming {
                isSyncing = true
                scrollView.contentOffset.x -= x.rounded(.down) * size
                isSyncing = false
            }
            follow()
            settleSoon()
        }

        private func animate(to target: PhotoMapCamera) {
            stopAnimation()
            var target = target
            target.center = target.center.nearest(to: camera.center)
            guard !UIAccessibility.isReduceMotionEnabled, window != nil else { return move(to: target) }
            let distance = hypot(target.center.x - camera.center.x, target.center.y - camera.center.y)
            let screens = distance * camera.worldSize / max(1, bounds.width)
            let duration = min(0.9, 0.3 + 0.07 * abs(target.zoom - camera.zoom) + 0.05 * min(4, screens))
            animation = (camera, target, CACurrentMediaTime(), duration)
            let link = CADisplayLink(target: self, selector: #selector(step))
            link.add(to: .main, forMode: .common)
            displayLink = link
        }

        @objc private func step(_ link: CADisplayLink) {
            guard let animation else { return stopAnimation() }
            let time = min(1, max(0, (link.targetTimestamp - animation.start) / animation.duration))
            let eased = time < 0.5 ? 4 * pow(time, 3) : 1 - pow(-2 * time + 2, 3) / 2
            if time == 1 { stopAnimation() }
            move(to: time == 1 ? animation.to : animation.from.moved(to: animation.to, by: eased))
        }

        private func stopAnimation() {
            animation = nil
            displayLink?.invalidate()
            displayLink = nil
        }

        private func takeOver() {
            stopAnimation()
            onTouch()
        }

        func scrollViewWillBeginDragging(_ scrollView: UIScrollView) { takeOver() }
        func scrollViewWillBeginZooming(_ scrollView: UIScrollView, with view: UIView?) { takeOver() }
        func viewForZooming(in scrollView: UIScrollView) -> UIView? { world }
        func scrollViewDidScroll(_ scrollView: UIScrollView) { if !isSyncing { readCamera() } }
        func scrollViewDidZoom(_ scrollView: UIScrollView) { if !isSyncing { readCamera() } }

        @objc private func zoomedIn(_ recognizer: UITapGestureRecognizer) {
            zoom(by: 1, around: recognizer.location(in: self))
        }

        @objc private func zoomedOut() { zoom(by: -1, around: CGPoint(x: bounds.midX, y: bounds.midY)) }

        private func zoom(by levels: Double, around point: CGPoint) {
            var target = camera
            target.zoom = min(Self.zooms.upperBound, max(Self.zooms.lowerBound, camera.zoom + levels))
            // The spot under the finger stays there.
            let offset = 1 / camera.worldSize - 1 / target.worldSize
            target.center.x += (point.x - bounds.midX) * offset
            target.center.y = min(1, max(0, target.center.y + (point.y - bounds.midY) * offset))
            onTouch()
            animate(to: target)
        }

        private func settleSoon() {
            settling?.cancel()
            settling = Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(130))
                guard !Task.isCancelled, let self else { return }
                onSettle(camera, bounds.size)
                placeNames()
            }
        }

        // MARK: - Content

        /// Shows one marker for each place.
        func show(
            _ places: [PhotoMapPlace], selected: PhotoMapPlace?,
            content: (PhotoMapPlace, Bool) -> any UIContentConfiguration
        ) {
            var current: Set<String> = []
            var changed = false
            for place in places {
                let key = place.id
                let isSelected = selected.map(place.overlaps) ?? false
                current.insert(key)
                if let marker = markers[key] {
                    guard marker.place != place || marker.isSelected != isSelected else { continue }
                    marker.view.configuration = content(place, isSelected)
                    marker.view.layer.zPosition = isSelected ? 1 : 0
                    markers[key] = Marker(view: marker.view, place: place, isSelected: isSelected)
                } else {
                    let view = content(place, isSelected).makeContentView()
                    view.bounds.size = CGSize(width: Self.markerSize, height: Self.markerSize)
                    view.layer.zPosition = isSelected ? 1 : 0
                    markersView.addSubview(view)
                    markers[key] = Marker(view: view, place: place, isSelected: isSelected)
                    view.alpha = 0
                    UIView.animate(withDuration: 0.18, delay: 0, options: .allowUserInteraction) { view.alpha = 1 }
                }
                changed = true
            }
            for (key, marker) in markers where !current.contains(key) {
                markers[key] = nil
                changed = true
                UIView.animate(withDuration: 0.18, delay: 0, options: .allowUserInteraction) {
                    marker.view.alpha = 0
                } completion: { _ in
                    marker.view.removeFromSuperview()
                }
            }
            guard changed, laidOutSize != .zero else { return }
            placeMarkers()
            placeNames()
        }

        func show(_ trips: [PhotoTrip]) {
            routes.show(trips)
            follow()
        }

        /// Puts everything where it belongs for the camera.
        private func follow() {
            guard laidOutSize != .zero else { return }
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            backdrop.show(camera, size: bounds.size, scale: traitCollection.displayScale)
            routes.move(camera, size: bounds.size)
            names.move(camera, size: bounds.size)
            placeMarkers()
            CATransaction.commit()
            if needsNames { placeNames() }
        }

        private func showBackdrop() {
            guard laidOutSize != .zero else { return }
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            backdrop.show(camera, size: bounds.size, scale: traitCollection.displayScale)
            CATransaction.commit()
        }

        private func placeMarkers() {
            for marker in markers.values {
                marker.view.center = camera.position(of: marker.place.point, in: bounds.size)
            }
        }

        private var needsNames: Bool {
            guard let last = namesCamera else { return true }
            let moved = last.position(of: camera.center, in: bounds.size)
            return abs(last.zoom - camera.zoom) > 0.2 || abs(moved.x - bounds.midX) > bounds.width / 6
                || abs(moved.y - bounds.midY) > bounds.height / 6
        }

        private func placeNames() {
            guard laidOutSize != .zero else { return }
            namesCamera = camera
            let below = Self.markerSize / 2 + 15
            let places = markers.values.sorted { $0.place.count > $1.place.count }.compactMap { marker in
                marker.place.name.map {
                    PhotoMapLabels.Label(text: $0, point: marker.place.point, offset: below, isPlace: true)
                }
            }
            let known = Set(places.map(\.text))
            let towns = towns().filter { !known.contains($0.text) }
            let labels = PhotoMapLabels.fitting(
                places + towns, camera: camera, size: bounds.size, covered: markers.values.map(\.view.frame),
                measure: names.size)
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            names.show(labels, scale: traitCollection.displayScale)
            names.move(camera, size: bounds.size)
            CATransaction.commit()
        }

        /// The towns around what is on screen that are large enough for the zoom, the largest first.
        private func towns() -> [PhotoMapLabels.Label] {
            guard camera.zoom >= 3 else { return [] }
            let area = camera.visible(in: bounds.size, margin: 0.2)
            return tiles.pieces(.labels, zoom: camera.zoom, in: area).flatMap { piece in
                piece.tile.towns.filter { $0.firstZoom <= camera.zoom }.map { town in
                    (
                        town,
                        PhotoMapPoint(
                            x: piece.square.minX + town.position.x * piece.square.width,
                            y: piece.square.minY + town.position.y * piece.square.height)
                    )
                }
            }
            .filter { area.contains(CGPoint(x: $0.1.x, y: $0.1.y)) }
            .sorted { ($0.0.firstZoom, $0.0.name) < ($1.0.firstZoom, $1.0.name) }
            .prefix(160)
            .map { town, point in
                PhotoMapLabels.Label(
                    text: town.name, point: PhotoMapPoint(x: point.x - point.x.rounded(.down), y: point.y))
            }
        }

        // MARK: - Choosing

        /// The markers on screen, the largest places first. Their views lie below the scroll view.
        override var accessibilityElements: [Any]? {
            get {
                markers.values
                    .filter { bounds.intersects($0.view.frame) }
                    .sorted { $0.place.count > $1.place.count }
                    .map { marker in
                        let element = PhotoMapMarkerElement(accessibilityContainer: self)
                        element.accessibilityLabel = marker.place.title
                        element.accessibilityValue = marker.place.count.formatted()
                        element.accessibilityTraits = marker.isSelected ? [.button, .selected] : .button
                        element.accessibilityFrameInContainerSpace = marker.view.frame
                        element.activate = { [weak self] in self?.onSelect(marker.place) }
                        return element
                    }
            }
            set {}
        }

        @objc private func tapped(_ recognizer: UITapGestureRecognizer) {
            let point = recognizer.location(in: markersView)
            let hit = markers.values
                .filter { $0.view.frame.insetBy(dx: -4, dy: -4).contains(point) }
                .min { distance($0.view.center, point) < distance($1.view.center, point) }
            onSelect(hit?.place)
        }

        private func distance(_ one: CGPoint, _ other: CGPoint) -> CGFloat { hypot(one.x - other.x, one.y - other.y) }
    }
#endif
