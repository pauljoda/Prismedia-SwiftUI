#if os(iOS)
    import MapKit
    import SwiftUI

    /// Where photos were taken.
    struct PhotoMapView: View {
        private struct Request: Hashable {
            let filters: PhotoFilters
            let contentRevision: Int
            let allowsNsfwContent: Bool
            let attempt: Int
        }

        private struct PlacesRequest: Hashable {
            let request: Request
            let view: Viewport?
        }

        private struct Viewport: Hashable {
            let zoom: Int
            let area: PhotoArea
        }

        @Environment(PrismediaAppEnvironment.self) private var environment
        @Environment(PrismediaAppRouter.self) private var router
        @Environment(PhotosPresenter.self) private var presenter
        @State private var visit: PhotoMapVisit
        @State private var libraries: [PhotoLibrary] = []
        @State private var overview: PhotoMapOverview?
        @State private var places: [PhotoMapPlace] = []
        /// Places all over the world, if there are photos in so much of it that the map may not show everything.
        @State private var spreadPlaces: [PhotoMapPlace] = []
        @State private var trips: [PhotoTrip]?
        /// Whether trips can be listed without taking the map its place.
        @State private var hasRoomForTrips = false
        @State private var view: Viewport?
        /// The part of the map whose places are loaded, which is larger than the screen.
        @State private var loadedPart: MKMapRect?
        @State private var move: PhotoMapMove?
        /// The filters the map last moved for, so that it only moves by itself when others are chosen.
        @State private var shownFilters: PhotoFilters?
        @State private var panelHeight: CGFloat = 0
        /// Whether the toolbar runs down the side, where there is only room for symbols.
        @State private var hasVerticalBar = false
        @State private var errorMessage: String?
        /// Raised to read everything again.
        @State private var attempt = 0
        let photos: PhotosDependencies

        private static let page = "map"
        private static let panelWidth: CGFloat = 342
        /// What Apple’s logo and its link take at the bottom of the map.
        private static let mapCreditHeight: CGFloat = 20
        /// What the whole world takes beside the list of trips.
        private static let leastMapWidth: CGFloat = 500
        /// From this size on, an area may not fit on the screen.
        private static let wideArea = MKMapRect.world.width / 8
        /// Tells countries apart, but not towns.
        private static let spreadZoom = 3
        /// How much is loaded beyond each edge, as a part of the size of the screen.
        private static let margin = 0.4

        init(photos: PhotosDependencies) {
            self.photos = photos
            let earlier: PhotoMapVisit? = photos.continuity.state(of: Self.page)
            _visit = State(initialValue: earlier ?? PhotoMapVisit())
            guard let earlier, let camera = earlier.camera else { return }
            _move = State(initialValue: PhotoMapMove(target: .camera(camera), isAnimated: false))
            // A map that shows everything does so again in the room there is now.
            if !earlier.showsEverything { _shownFilters = State(initialValue: earlier.filters) }
        }

        var body: some View {
            GeometryReader { geometry in
                let isWide = geometry.size.width >= PhotoGrid.wideWidth
                let covered = covered(geometry.safeAreaInsets, isWide: isWide)
                controls(isWide: isWide)
                    .background { map(covered: covered) }
                    .onChange(of: geometry.size) { keepEverything() }
                    .onChange(of: covered) { keepEverything() }
                    .onChange(of: geometry.size.width - Self.panelWidth >= Self.leastMapWidth, initial: true) {
                        hasRoomForTrips = $1
                    }
            }
            // It opens for a name in a dialog, which needs no room on the page.
            .ignoresSafeArea(.keyboard)
            .background { PrismediaVerticalBarReader { hasVerticalBar = $0 } }
            .navigationTitle("Map")
            .prismediaInlineNavigationTitle()
            .toolbar { toolbar }
            // The title would lie over the names on the map.
            .toolbar(removing: .title)
            .toolbarBackgroundVisibility(.hidden, for: .navigationBar)
            .carried(visit, as: Self.page, in: photos)
            .task(id: request) { await loadOverview() }
            .task(id: PlacesRequest(request: request, view: view)) { await loadPlaces() }
            .task(id: [environment.contentRevision, attempt]) { await loadTrips() }
            .task { libraries = (try? await photos.service.libraries()) ?? [] }
            .task {
                // On another display, the panel can cover the place that it is about.
                if let selected { move = PhotoMapMove(target: .place(selected)) }
            }
        }

        private var request: Request {
            Request(
                filters: filters, contentRevision: environment.contentRevision,
                allowsNsfwContent: environment.allowsNsfwContent, attempt: attempt)
        }

        private var filters: PhotoFilters { visit.filters }
        private var days: PhotoDayRange? { visit.days }
        private var selected: PhotoMapPlace? { visit.selected }

        // MARK: - Trips

        /// The trip whose days are chosen.
        private var trip: PhotoTrip? { trips?.first { $0.days == days } }

        /// The trips that touch the chosen days.
        private var matchingTrips: [PhotoTrip] {
            (trips ?? []).filter { trip in
                days.map { trip.firstDay <= $0.last && trip.lastDay >= $0.first } ?? true
            }
        }

        private var showsTrips: Bool { visit.showsTrips ?? hasRoomForTrips }
        private var listsTrips: Bool { selected == nil && trip == nil && showsTrips && !matchingTrips.isEmpty }
        private var hasPanel: Bool { selected != nil || trip != nil || listsTrips }

        // MARK: - Map

        private func map(covered: EdgeInsets) -> some View {
            PhotoMapCanvas(
                places: places, selected: selected, trips: showsTrips || trip != nil ? matchingTrips : [],
                covered: covered, move: move, onSelect: choose, onTouch: { visit.showsEverything = false },
                onSettle: settle)
        }

        private func covered(_ safeArea: EdgeInsets, isWide: Bool) -> EdgeInsets {
            var covered = safeArea
            if hasPanel, isWide { covered.trailing += Self.panelWidth + PrismediaSpacing.medium }
            if hasPanel, !isWide { covered.bottom += panelHeight + PrismediaSpacing.small }
            return covered
        }

        private func controls(isWide: Bool) -> some View {
            HStack(alignment: .bottom, spacing: 0) {
                VStack(spacing: PrismediaSpacing.small) {
                    if photos.isAdministrator, filters == PhotoFilters(), let count = overview?.unplacedCount, count > 0
                    {
                        Button {
                            router.open(page: PhotosRoute.reviewPage(.list(.noPlace)))
                        } label: {
                            Label("\(count) Without Place", systemImage: "mappin.slash")
                                .font(.footnote.weight(.semibold).monospacedDigit())
                                .padding(.horizontal, PrismediaSpacing.medium)
                                .frame(minHeight: 36)
                                .glassEffect(.regular.interactive(), in: .rect(cornerRadius: PrismediaRadius.control))
                                .frame(minHeight: 44)
                                .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, isWide ? 0 : PrismediaSpacing.small)
                        .accessibilityIdentifier("photos.map.no-place")
                    }
                    if let errorMessage {
                        PrismediaRetryView(title: String(localized: "Couldn’t Load Map"), message: errorMessage) {
                            attempt += 1
                        }
                        .padding(PrismediaSpacing.large)
                        .glassEffect(.regular, in: .rect(cornerRadius: PrismediaRadius.card))
                    }
                    Spacer(minLength: 0)
                    if isEmpty { empty }
                    Spacer(minLength: 0)
                    HStack(alignment: .bottom) {
                        // Not between the panel and the names of places right above it.
                        if isWide || !hasPanel {
                            Link("Places: GeoNames", destination: URL(string: "https://www.geonames.org")!)
                                .font(.caption2)
                                .foregroundStyle(PrismediaColor.textSecondary)
                                .frame(minHeight: 44, alignment: .bottom)
                                .contentShape(.rect)
                                .padding(.bottom, Self.mapCreditHeight)
                        }
                        Spacer()
                        if area != nil {
                            Button("Show All", systemImage: "arrow.up.left.and.arrow.down.right") { showAll() }
                                .labelStyle(.iconOnly)
                                .frame(width: 44, height: 44)
                                .contentShape(.circle)
                                .buttonStyle(.plain)
                                .glassEffect(.regular.interactive(), in: .circle)
                        }
                    }
                    .padding(.horizontal, isWide ? 0 : PrismediaSpacing.small)
                    if !isWide {
                        panel(isWide: false)
                            .onGeometryChange(for: CGFloat.self, of: \.size.height) { panelHeight = $0 }
                    }
                }
                .padding([.horizontal, .bottom], isWide ? PrismediaSpacing.medium : PrismediaSpacing.small)
                if isWide, hasPanel {
                    panel(isWide: true)
                        .frame(width: Self.panelWidth)
                        .padding([.vertical, .trailing], PrismediaSpacing.medium)
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(.snappy(duration: 0.25), value: hasPanel)
        }

        @ViewBuilder
        private func panel(isWide: Bool) -> some View {
            if hasPanel {
                Group {
                    if let selected {
                        PhotoMapPanel(
                            title: selected.title, days: selected.days, filters: filters(for: selected),
                            photos: photos, isWide: isWide, rename: renameButton(for: selected),
                            open: { router.open(page: PhotosRoute.place(selected, days: days)) },
                            close: { visit.selected = nil }
                        )
                        .id(filters(for: selected))
                    } else if let trip {
                        PhotoMapPanel(
                            title: trip.name, days: trip.days, filters: filters, photos: photos, isWide: isWide,
                            rename: renameButton(for: trip), open: { router.open(page: PhotosRoute.trip(trip)) },
                            close: { chooseDays(nil) }
                        )
                        .id(filters)
                    } else {
                        PhotoMapTripList(
                            trips: matchingTrips, isWide: isWide, choose: { chooseDays($0.days) },
                            close: { visit.showsTrips = false })
                    }
                }
                .clipShape(.rect(cornerRadius: PrismediaRadius.panel))
                .glassEffect(.regular, in: .rect(cornerRadius: PrismediaRadius.panel))
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }

        private var isEmpty: Bool { overview?.placedCount == 0 }

        private var empty: some View {
            ContentUnavailableView {
                Label("No Photos on the Map", systemImage: "mappin.slash")
            } actions: {
                if filters != PhotoFilters() {
                    PrismediaButton("Clear Filters") {
                        visit.choices = PhotoFilters()
                        visit.days = nil
                    }
                }
            }
            .fixedSize()
        }

        @ToolbarContentBuilder
        private var toolbar: some ToolbarContent {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    presenter.showSheet(
                        PhotoMapDatesSheet(days: overview?.days ?? [], chosen: days, onChoose: chooseDays))
                } label: {
                    if let days, !hasVerticalBar {
                        // The toolbar would leave out the text of a label.
                        HStack(spacing: PrismediaSpacing.small) {
                            Image(systemName: "calendar")
                            Text(PhotoDateText.days(days)).font(.subheadline.weight(.semibold).monospacedDigit())
                        }
                        .padding(.horizontal, PrismediaSpacing.extraSmall)
                    } else {
                        Label("Dates", systemImage: "calendar")
                    }
                }
                .disabled(overview?.days.isEmpty ?? true)
                .accessibilityIdentifier("photos.map.dates")
            }
            ToolbarItemGroup(placement: .primaryAction) {
                if trips?.isEmpty == false {
                    Toggle(
                        "Trips", systemImage: "point.topleft.down.to.point.bottomright.curvepath",
                        isOn: Binding {
                            showsTrips
                        } set: {
                            toggleTrips($0)
                        }
                    )
                    .accessibilityIdentifier("photos.map.trips-toggle")
                }
                PhotoOptionsMenu(
                    density: nil, filters: $visit.choices, libraries: libraries,
                    isAdministrator: photos.isAdministrator,
                    allowsNsfwContent: environment.allowsNsfwContent)
            }
        }

        // MARK: - Choosing

        private func choose(_ place: PhotoMapPlace?) {
            guard let place else {
                visit.selected = nil
                return
            }
            if let selected, selected.area == place.area {
                visit.showsEverything = false
                move = PhotoMapMove(target: .area(place.area))
            } else {
                visit.selected = place
                visit.showsEverything = false
                move = PhotoMapMove(target: .place(place))
            }
        }

        private func chooseDays(_ days: PhotoDayRange?) {
            visit.selected = nil
            visit.days = days
        }

        private func toggleTrips(_ isShown: Bool) {
            visit.showsTrips = isShown
            if isShown { visit.selected = nil }
            if !isShown, trip != nil { chooseDays(nil) }
        }

        private func filters(for place: PhotoMapPlace) -> PhotoFilters {
            var filters = filters
            filters.area = place.area
            return filters
        }

        // MARK: - Naming

        private func renameButton(for trip: PhotoTrip) -> PhotoRenameButton? {
            guard let isRenamed = trip.isRenamed else { return nil }
            return PhotoRenameButton(title: "Rename Trip", name: trip.name, isRenamed: isRenamed) { name in
                try await photos.service.rename(trip, to: name)
                photos.detail.onEntityMutated()
            }
        }

        private func renameButton(for place: PhotoMapPlace) -> PhotoRenameButton? {
            guard photos.isAdministrator, let town = place.town else { return nil }
            return PhotoRenameButton(title: "Rename Place", name: town.name, isRenamed: town.isRenamed) { name in
                try await photos.service.rename(town, to: name)
                await refresh(place)
                photos.detail.onEntityMutated()
            }
        }

        /// Reads the chosen place again, which can go by another name now.
        private func refresh(_ place: PhotoMapPlace) async {
            guard let view,
                let places = try? await photos.service.mapPlaces(filters, zoom: view.zoom, in: view.area),
                visit.selected == place
            else { return }
            self.places = places
            visit.selected = places.first { $0.area == place.area } ?? places.first(where: place.overlaps)
        }

        // MARK: - Position

        /// The area around everything that is shown.
        private var area: PhotoArea? { trip?.area ?? overview?.area }

        private func showAll(isAnimated: Bool = true) {
            guard let area else { return }
            visit.showsEverything = true
            move = PhotoMapMove(target: .area(area, places: spreadPlaces), isAnimated: isAnimated)
        }

        /// Fits a map that shows everything to the room it has now.
        private func keepEverything() {
            if visit.showsEverything { showAll() }
        }

        /// Trips decide whether there is a panel, and with it how much room the map has.
        private func showAllOnce() {
            guard overview != nil, trips != nil, shownFilters != filters else { return }
            let isFirst = shownFilters == nil
            shownFilters = filters
            showAll(isAnimated: !isFirst)
        }

        /// Asks for the places around what is on screen, unless they are there already.
        private func settle(_ camera: MapCamera, _ visible: MKMapRect, _ zoom: Int) {
            visit.camera = camera
            if zoom == view?.zoom, loadedPart?.contains(visible) == true { return }
            let part = visible.insetBy(dx: -visible.width * Self.margin, dy: -visible.height * Self.margin)
            loadedPart = part
            view = Viewport(zoom: zoom, area: PhotoArea(part))
        }

        // MARK: - Loading

        private func loadOverview() async {
            await load {
                let overview = try await photos.service.mapOverview(filters)
                return (overview, try await loadSpreadPlaces(in: overview.area))
            } show: { (found: (PhotoMapOverview, [PhotoMapPlace])) in
                (overview, spreadPlaces) = found
                showAllOnce()
            }
        }

        private func loadSpreadPlaces(in area: PhotoArea?) async throws -> [PhotoMapPlace] {
            guard let area, max(area.mapRect.width, area.mapRect.height) > Self.wideArea else { return [] }
            return try await photos.service.mapPlaces(filters, zoom: Self.spreadZoom, in: area)
        }

        private func loadPlaces() async {
            guard let view else { return }
            await load {
                try await photos.service.mapPlaces(filters, zoom: view.zoom, in: view.area)
            } show: {
                places = $0
            }
        }

        private func loadTrips() async {
            await load {
                try await photos.service.trips()
            } show: {
                trips = $0
                showAllOnce()
            }
        }

        private func load<Result>(_ read: () async throws -> Result, show: (Result) -> Void) async {
            do {
                let result = try await read()
                guard !Task.isCancelled else { return }
                errorMessage = nil
                show(result)
            } catch {
                if !Task.isCancelled { errorMessage = error.localizedDescription }
            }
        }
    }

    #if DEBUG
        #Preview("Photo Map") {
            PhotosPreview { PhotoMapView(photos: $0) }
        }

        #Preview("Photo Map, Empty") {
            PhotosPreview(.empty) { PhotoMapView(photos: $0) }
        }

        #Preview("Photo Map, Error") {
            PhotosPreview(.failure) { PhotoMapView(photos: $0) }
        }
    #endif
#endif
