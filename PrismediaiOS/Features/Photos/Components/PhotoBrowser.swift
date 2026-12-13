#if os(iOS)
    import SwiftUI

    /// The photos of a page by day or month, with everything that can be done with them.
    struct PhotoBrowser<Header: View>: View {
        private struct Request: Hashable {
            let filters: PhotoFilters
            let contentRevision: Int
            let allowsNsfwContent: Bool
        }

        private struct LayoutRequest: Hashable {
            let revision: Int
            let width: CGFloat
            let density: PhotoDensity
            let arrangement: PhotoArrangement
        }

        private struct OpenedPhoto: Identifiable {
            var position: Int
            let id = 0
        }

        @Environment(PrismediaAppEnvironment.self) private var environment
        @AppStorage("photos.arrangement") private var arrangement = PhotoArrangement.days
        @AppStorage("photos.density") private var density = PhotoDensity.initial
        @State private var store: PhotoTimelineStore
        @State private var grid = PhotoGrid()
        @State private var selection = PhotoSelection()
        @State private var filters = PhotoFilters()
        @State private var libraries: [PhotoLibrary] = []
        @State private var loadedRequest: Request?
        @State private var scroll = ScrollPosition()
        @State private var width: CGFloat = 0
        @State private var headerHeight: CGFloat = 0
        @State private var isScrolling = false
        /// The part of the page that is drawn, in steps of ``step``, so that scrolling rarely changes it.
        @State private var drawn = 0...6
        @State private var opened: OpenedPhoto?
        /// A day to show once the page has been laid out again.
        @State private var pendingDay: LocalDay?
        /// Distance from the top of the screen of the spot that a pinch keeps in place.
        @State private var pinchedAt: CGFloat = 0
        @State private var pinchStart: CGFloat?
        /// Whether something was changed in the viewer.
        @State private var hasChanges = false
        @Namespace private var namespace
        let photos: PhotosDependencies
        let scope: PhotoFilters
        let showsAnniversaries: Bool
        let header: Header

        private static var step: CGFloat { 200 }

        init(
            photos: PhotosDependencies, scope: PhotoFilters = PhotoFilters(), showsAnniversaries: Bool = false,
            @ViewBuilder header: () -> Header
        ) {
            self.photos = photos
            self.scope = scope
            self.showsAnniversaries = showsAnniversaries
            self.header = header()
            _store = State(initialValue: PhotoTimelineStore(service: photos.service))
        }

        var body: some View {
            content
                .prismediaScreenBackground()
                .prismediaInlineNavigationTitle()
                .toolbar { toolbar }
                .task(id: request) {
                    guard request != loadedRequest else { return }
                    store.service = photos.service
                    await store.load(request.filters)
                    if !Task.isCancelled { loadedRequest = request }
                }
                .task { libraries = (try? await photos.service.libraries()) ?? [] }
                .fullScreenCover(item: $opened, onDismiss: closeViewer) { item in
                    PhotoViewer(photos: photos, store: store, opening: item.position) { position in
                        opened?.position = position
                        revealPhoto(at: position)
                    } onChange: {
                        hasChanges = true
                    }
                    .navigationTransition(.zoom(sourceID: opened?.position ?? item.position, in: namespace))
                }
        }

        private var request: Request {
            Request(
                filters: filters.narrowed(to: scope), contentRevision: environment.contentRevision,
                allowsNsfwContent: environment.allowsNsfwContent)
        }

        private var layoutRequest: LayoutRequest {
            LayoutRequest(
                revision: store.revision, width: gridWidth, density: density, arrangement: arrangement)
        }

        private var isWide: Bool { width >= PhotoGrid.wideWidth }
        private var leadingInset: CGFloat { isWide ? PrismediaSpacing.extraLarge : 0 }
        /// Room beside the photos for the years. Phones show the months' calendars with a margin instead.
        private var trailingInset: CGFloat { isWide ? 48 : 0 }
        private var sideMargin: CGFloat { !isWide && arrangement == .months ? PrismediaSpacing.large : 0 }
        private var gridWidth: CGFloat { max(0, width - leadingInset - trailingInset - 2 * sideMargin).rounded(.down) }

        @ViewBuilder
        private var content: some View {
            switch store.phase {
            case .loading:
                PrismediaLoadingView("Loading Photos")
            case .failed(let message):
                PrismediaRetryView(title: String(localized: "Couldn’t Load Photos"), message: message) {
                    Task { await store.reload() }
                }
                .padding(PrismediaSpacing.extraLarge)
            case .unsupported:
                ContentUnavailableView(
                    "Update Your Server", systemImage: "server.rack",
                    description: Text("Photos needs Prismedia 3.9 or later."))
            case .ready:
                ZStack {
                    // Measured apart from the photos, which are briefly wider than the screen when it changes.
                    Color.clear.onGeometryChange(for: CGFloat.self, of: \.size.width) { width = $0 }
                    timeline
                }
            }
        }

        private var timeline: some View {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    VStack(alignment: .leading, spacing: 0) {
                        header
                        if !anniversaries.isEmpty {
                            PhotoAnniversaries(days: anniversaries, store: store, open: show)
                        }
                        if let error = store.photoError {
                            PrismediaRetryView(
                                title: String(localized: "Some Photos Couldn’t Be Loaded"), message: error
                            ) { Task { await store.loadPhotos(at: visiblePositions) } }
                            .padding(PrismediaSpacing.large)
                        }
                    }
                    .onGeometryChange(for: CGFloat.self, of: \.size.height) { headerHeight = $0 }
                    grids
                        .padding(.leading, leadingInset + sideMargin)
                }
                .frame(width: width, alignment: .leading)
            }
            .scrollPosition($scroll)
            .scrollIndicators(.hidden)
            .onScrollGeometryChange(for: CGRect.self) { geometry in
                CGRect(
                    x: 0, y: geometry.contentOffset.y + geometry.contentInsets.top, width: 0,
                    height: geometry.containerSize.height - geometry.contentInsets.top - geometry.contentInsets.bottom)
            } action: { _, visible in
                grid.offset = visible.minY - headerHeight
                grid.viewport = visible.height
                let first = Int((grid.offset / Self.step).rounded(.down))
                let last = Int(((grid.offset + visible.height) / Self.step).rounded(.up))
                if drawn != first...max(first, last) { drawn = first...max(first, last) }
            }
            .onScrollPhaseChange { _, phase in isScrolling = phase.isScrolling }
            .simultaneousGesture(pinch)
            .overlay(alignment: .trailing) { scrubber }
            .overlay { if store.timeline.total == 0 { empty } }
            .onChange(of: layoutRequest, initial: true) { layOut() }
            .refreshable { await store.reload() }
            .accessibilityIdentifier("photos.timeline")
        }

        @ViewBuilder
        private var grids: some View {
            // A screen more on each side is drawn, so that photos are there before they scroll into view.
            let margin = max(Self.step * 2, grid.viewport)
            let visible =
                CGFloat(drawn.lowerBound) * Self.step - margin...CGFloat(drawn.upperBound) * Self.step + margin
            switch grid.arrangement {
            case .days:
                PhotoDaysGrid(
                    layout: grid.days, visible: visible, store: store, selection: selection, namespace: namespace,
                    open: open, toggle: toggle, toggleDay: toggle
                ) { photo, _, _ in
                    Button(
                        photo.isFavorite ? "Remove from Favorites" : "Add to Favorites",
                        systemImage: photo.isFavorite ? "heart.slash" : "heart"
                    ) { toggleFavorite(photo) }
                }
                .task(id: visiblePositions) {
                    try? await Task.sleep(for: .milliseconds(60))
                    guard !Task.isCancelled else { return }
                    await store.loadPhotos(at: visiblePositions)
                }
                .id(PhotoArrangement.days)
            case .months:
                PhotoMonthsGrid(layout: grid.months, visible: visible, store: store, open: show)
                    .id(PhotoArrangement.months)
            }
        }

        private var visiblePositions: Range<Int> {
            guard grid.arrangement == .days else { return 0..<0 }
            let margin = Self.step * 2
            return grid.days.photos(
                from: CGFloat(drawn.lowerBound) * Self.step - margin,
                to: CGFloat(drawn.upperBound) * Self.step + margin)
        }

        private var anniversaries: [LocalDay] {
            showsAnniversaries && filters == PhotoFilters() ? PhotoDateText.anniversaries(in: store.timeline.days) : []
        }

        private var scrubber: some View {
            PhotoScrubber(grid: grid, isScrolling: isScrolling, showsYears: isWide) { offset in
                scroll.scrollTo(y: headerHeight + offset)
            }
            .frame(width: 200)
            .padding(.vertical, PrismediaSpacing.small)
        }

        @ViewBuilder
        private var empty: some View {
            if filters == PhotoFilters() {
                ContentUnavailableView("No Photos", systemImage: "photo.on.rectangle.angled")
            } else {
                ContentUnavailableView {
                    Label("No Matching Photos", systemImage: "line.3.horizontal.decrease")
                } actions: {
                    PrismediaButton("Clear Filters") { filters = PhotoFilters() }
                }
            }
        }

        @ToolbarContentBuilder
        private var toolbar: some ToolbarContent {
            ToolbarItem(placement: .principal) {
                Picker("Arrangement", selection: $arrangement) {
                    Text("Days").tag(PhotoArrangement.days)
                    Text("Months").tag(PhotoArrangement.months)
                }
                .pickerStyle(.segmented)
                .fixedSize()
            }
            ToolbarItem(placement: .primaryAction) {
                PhotoOptionsMenu(
                    density: $density, filters: $filters, libraries: libraries,
                    isAdministrator: photos.isAdministrator, allowsNsfwContent: environment.allowsNsfwContent)
            }
        }

        // MARK: - Layout

        private func layOut() {
            guard gridWidth > 0, store.phase == .ready else { return }
            let offset = grid.layOut(
                store.timeline, width: gridWidth, density: density, arrangement: arrangement, keeping: pinchedAt)
            pinchedAt = 0
            if let day = pendingDay {
                pendingDay = nil
                scroll.scrollTo(y: headerHeight + grid.position(of: day))
            } else if offset != grid.offset {
                scroll.scrollTo(y: headerHeight + offset)
            }
        }

        private func show(_ day: LocalDay) {
            if arrangement == .days {
                withAnimation(.snappy) { scroll.scrollTo(y: headerHeight + grid.position(of: day)) }
            } else {
                pendingDay = day
                arrangement = .days
            }
        }

        private var pinch: some Gesture {
            MagnifyGesture()
                .onChanged { value in
                    let change = value.magnification / (pinchStart ?? 1)
                    guard change > 1.3 || change < 0.77 else { return }
                    pinchStart = value.magnification
                    pinchedAt = max(0, value.startLocation.y)
                    withAnimation(.snappy(duration: 0.25)) { resize(larger: change > 1) }
                }
                .onEnded { _ in pinchStart = nil }
        }

        /// Pinching past the smallest photos shows months, and spreading months shows days again.
        private func resize(larger: Bool) {
            if arrangement == .months {
                if larger { arrangement = .days }
            } else if let next = larger ? density.larger : density.smaller {
                density = next
            } else if !larger {
                arrangement = .months
            }
        }

        // MARK: - Photos

        private func open(_ position: Int) {
            guard store.photo(at: position) != nil else { return }
            store.isHeld = true
            opened = OpenedPhoto(position: position)
        }

        /// Keeps the page at the photo in the viewer, so that closing it returns to its place.
        private func revealPhoto(at position: Int) {
            guard let (section, row) = grid.days.placement(of: position) else { return }
            let top = section.top + row.top
            if top < grid.offset || top + row.height > grid.offset + grid.viewport {
                scroll.scrollTo(y: max(0, headerHeight + top - (grid.viewport - row.height) / 2))
            }
        }

        private func closeViewer() {
            store.isHeld = false
            if hasChanges {
                hasChanges = false
                photos.detail.onEntityMutated()
            } else if store.isOutdated {
                Task { await store.reload() }
            }
        }

        private func toggle(_ position: Int, in day: PhotoDay) {
            guard let photo = store.photo(at: position) else { return }
            selection.set(!selection.contains(photo.id), [photo], on: day.date)
        }

        private func toggle(_ day: PhotoDay) {
            Task {
                guard let photos = try? await store.readPhotos(at: day.positions) else { return }
                selection.set(!selection.contains(day), photos, on: day.date)
            }
        }

        private func toggleFavorite(_ photo: EntityThumbnail) {
            store.update(photo.id) { $0.isFavorite.toggle() }
            Task {
                do {
                    try await photos.service.setFavorite(!photo.isFavorite, photoID: photo.id)
                    photos.detail.onEntityMutated()
                } catch {
                    store.update(photo.id) { $0.isFavorite = photo.isFavorite }
                }
            }
        }
    }
#endif
