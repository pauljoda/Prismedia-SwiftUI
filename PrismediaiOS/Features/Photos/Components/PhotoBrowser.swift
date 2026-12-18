#if os(iOS)
    import SwiftUI

    /// The photos of a page by day or month, with everything that can be done with them.
    struct PhotoBrowser<Header: View>: View {
        private struct LayoutRequest: Hashable {
            let revision: Int
            let width: CGFloat
            let density: PhotoDensity
            let arrangement: PhotoArrangement
            let headingHeight: CGFloat
            let minimumDayWidth: CGFloat
        }

        @Environment(PrismediaAppEnvironment.self) private var environment
        @Environment(PhotosPresenter.self) private var presenter
        @AppStorage("photos.arrangement") private var arrangement = PhotoArrangement.days
        @AppStorage("photos.density") private var density = PhotoDensity.initial
        @ScaledMetric(relativeTo: .headline) private var dayHeadingHeight: CGFloat = 44
        @ScaledMetric(relativeTo: .headline) private var monthHeadingHeight: CGFloat = 60
        @ScaledMetric(relativeTo: .headline) private var minimumDayWidth: CGFloat = 192
        @State private var visit: PhotoBrowserVisit
        @State private var grid = PhotoGrid()
        @State private var libraries: [PhotoLibrary] = []
        @State private var scroll = ScrollPosition()
        @State private var width: CGFloat = 0
        @State private var headerHeight: CGFloat = 0
        @State private var isScrolling = false
        /// The part of the page that is drawn, in steps of ``step``, so that scrolling rarely changes it.
        @State private var drawn = 0...6
        /// Where the page was before the screen was folded. It stays there until somebody scrolls.
        @State private var restored: PhotoAnchor?
        /// Distance from the top of the screen of the spot that a pinch keeps in place.
        @State private var pinchedAt: CGFloat = 0
        @State private var pinchStart: CGFloat?
        @State private var slide = PhotoSlide()
        @State private var action: PhotoAction?
        @State private var errorMessage: String?
        let photos: PhotosDependencies
        let scope: PhotoFilters
        let showsAnniversaries: Bool
        /// Takes photos out of the album that is shown, if they can be.
        let remove: (([UUID]) async throws -> Void)?
        let header: Header

        private static var step: CGFloat { 200 }

        init(
            photos: PhotosDependencies, scope: PhotoFilters = PhotoFilters(), showsAnniversaries: Bool = false,
            remove: (([UUID]) async throws -> Void)? = nil, @ViewBuilder header: () -> Header
        ) {
            self.photos = photos
            self.scope = scope
            self.showsAnniversaries = showsAnniversaries
            self.remove = remove
            self.header = header()
            let earlier: PhotoBrowserVisit? = photos.continuity.state(of: scope)
            _visit = State(initialValue: earlier ?? PhotoBrowserVisit(service: photos.service))
            _restored = State(initialValue: earlier?.grid?.top)
        }

        var body: some View {
            content
                .prismediaScreenBackground()
                .prismediaInlineNavigationTitle()
                .toolbar { toolbar }
                .toolbarVisibility(selection.isActive ? .hidden : .automatic, for: .tabBar)
                .navigationBarBackButtonHidden(selection.isActive)
                .photoActions($action, photos: photos, onFinish: finish)
                .alert(
                    "Couldn’t Save",
                    isPresented: Binding {
                        errorMessage != nil
                    } set: {
                        if !$0 { errorMessage = nil }
                    }
                ) {
                } message: {
                    Text(errorMessage ?? "")
                }
                .onChange(of: arrangement) { if arrangement == .months { selection.end() } }
                .carried(visit, as: scope, in: photos)
                .onAppear { visit.grid = grid }
                .onChange(of: store.viewedPosition) { _, position in
                    if let position { revealPhoto(at: position) }
                }
                .task(id: request) {
                    guard request != visit.loadedRequest else { return }
                    store.service = photos.service
                    await store.load(request.filters)
                    if !Task.isCancelled { visit.loadedRequest = request }
                }
                .task { libraries = (try? await photos.service.libraries()) ?? [] }
        }

        private var store: PhotoTimelineStore { visit.store }
        private var selection: PhotoSelection { visit.selection }

        private var request: PhotoBrowserVisit.Request {
            .init(
                filters: visit.filters.narrowed(to: scope), contentRevision: environment.contentRevision,
                allowsNsfwContent: environment.allowsNsfwContent)
        }

        private var layoutRequest: LayoutRequest {
            LayoutRequest(
                revision: store.revision, width: gridWidth, density: density, arrangement: arrangement,
                headingHeight: arrangement == .months
                    ? monthHeadingHeight : max(PrismediaLayout.minimumHitTarget, dayHeadingHeight),
                minimumDayWidth: minimumDayWidth)
        }

        private var isWide: Bool { width >= PhotoGrid.wideWidth }
        private var leadingInset: CGFloat { isWide ? PrismediaSpacing.extraLarge : 0 }
        /// Room beside the photos for the track and its years. Phones show the months' calendars with a margin instead.
        private var trailingInset: CGFloat { isWide ? 56 : 0 }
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
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .unsupported:
                ContentUnavailableView(
                    "Update Your Server", systemImage: "server.rack",
                    description: Text("Photos needs Prismedia 3.9 or later."))
            case .ready:
                // The photos keep the width they were laid out for until the next measurement. As an overlay they
                // cannot hold the page open at that width when the screen gets narrower.
                Color.clear
                    .onGeometryChange(for: CGFloat.self, of: \.size.width) { width = $0 }
                    .overlay(alignment: .topLeading) { timeline }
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
                    // Lines up with the photos, and ends before the years.
                    .padding(.leading, isWide ? leadingInset - PrismediaSpacing.large : 0)
                    .padding(.trailing, trailingInset)
                    if store.timeline.total == 0 {
                        // Keep empty-state actions below the header, including Photo Backup on a new server.
                        empty.frame(maxWidth: .infinity)
                    } else {
                        grids.padding(.leading, leadingInset + sideMargin)
                    }
                }
                .frame(width: width, alignment: .leading)
            }
            .scrollPosition($scroll)
            .scrollIndicators(.hidden)
            .onScrollGeometryChange(for: CGRect.self) { geometry in
                // The size of the container leaves out what the bars cover.
                CGRect(
                    x: 0, y: geometry.contentOffset.y + geometry.contentInsets.top, width: 0,
                    height: geometry.containerSize.height)
            } action: { _, visible in
                grid.offset = visible.minY - headerHeight
                grid.viewport = visible.height
                let first = Int((grid.offset / Self.step).rounded(.down))
                let last = Int(((grid.offset + visible.height) / Self.step).rounded(.up))
                if drawn != first...max(first, last) { drawn = first...max(first, last) }
            }
            .onScrollPhaseChange { _, phase in
                isScrolling = phase.isScrolling
                if phase == .interacting { restored = nil }
            }
            .onChange(of: headerHeight) { showRestored() }
            .simultaneousGesture(pinch)
            .overlay(alignment: .trailing) { scrubber }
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
                    layout: grid.days, visible: visible, store: store, selection: selection,
                    headingInset: isWide ? 0 : PrismediaSpacing.large, open: open,
                    toggle: toggle, toggleDay: toggle
                ) { photo, position, day in
                    menu(photo, at: position, in: day)
                }
                .gesture(SlideGesture(isEnabled: selection.isActive, onChange: slide))
                .task(id: store.need(visiblePositions)) {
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

        @ViewBuilder
        private func menu(_ photo: EntityThumbnail, at position: Int, in day: PhotoDay) -> some View {
            Button("Select", systemImage: "checkmark.circle") { toggle(position, in: day) }
            Button(
                photo.isFavorite ? "Remove from Favorites" : "Add to Favorites",
                systemImage: photo.isFavorite ? "heart.slash" : "heart"
            ) { setFavorite(!photo.isFavorite, [photo]) }
            Button("Add to Album", systemImage: "rectangle.stack.badge.plus") { action = .addToAlbum([photo]) }
            if remove != nil {
                Button("Remove from Album", systemImage: "rectangle.stack.badge.minus") { removeFromAlbum([photo.id]) }
            }
            Button("Edit", systemImage: "slider.horizontal.3") { action = .edit([photo]) }
            if photos.isAdministrator {
                Button("Delete", systemImage: "trash", role: .destructive) { action = .delete([photo]) }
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
            showsAnniversaries && visit.filters == PhotoFilters()
                ? PhotoDateText.anniversaries(in: store.timeline.days) : []
        }

        private var scrubber: some View {
            PhotoScrubber(grid: grid, isScrolling: isScrolling, isWide: isWide, scroll: jump)
                .frame(width: 200)
                .padding(.vertical, PrismediaSpacing.small)
        }

        private func jump(_ offset: CGFloat) {
            restored = nil
            if offset > 0 { scroll.scrollTo(y: headerHeight + offset) } else { scroll.scrollTo(edge: .top) }
        }

        @ViewBuilder
        private var empty: some View {
            if visit.filters == PhotoFilters() {
                ContentUnavailableView("No Photos", systemImage: "photo.on.rectangle.angled")
            } else {
                ContentUnavailableView {
                    Label("No Matching Photos", systemImage: "line.3.horizontal.decrease")
                } actions: {
                    PrismediaButton("Clear Filters") { visit.filters = PhotoFilters() }
                }
            }
        }

        @ToolbarContentBuilder
        private var toolbar: some ToolbarContent {
            if selection.isActive {
                PhotoSelectionToolbar(
                    selection: selection, photos: photos, allowsNsfwContent: environment.allowsNsfwContent,
                    perform: { action = $0 },
                    setFavorite: { setFavorite($0, selection.photos) },
                    setNsfw: setNsfw,
                    selectAll: selectAll,
                    remove: remove == nil ? nil : { removeFromAlbum(selection.photoIDs) })
            } else {
                ToolbarItem(placement: .principal) {
                    Picker("Arrangement", selection: $arrangement) {
                        Text("Days").tag(PhotoArrangement.days)
                        Text("Months").tag(PhotoArrangement.months)
                    }
                    .pickerStyle(.segmented)
                    .fixedSize()
                }
                ToolbarItemGroup(placement: .primaryAction) {
                    if grid.marks.count > 1 {
                        PhotoMonthMenu(marks: grid.marks, jump: jump)
                    }
                    if arrangement == .days, store.timeline.total > 0 {
                        Button("Select", systemImage: "checkmark.circle") { selection.begin() }
                            .accessibilityIdentifier("photos.select")
                    }
                    PhotoOptionsMenu(
                        density: $density, filters: $visit.filters, libraries: libraries,
                        isAdministrator: photos.isAdministrator, allowsNsfwContent: environment.allowsNsfwContent)
                }
            }
        }

        // MARK: - Layout

        private func layOut() {
            guard gridWidth > 0, store.phase == .ready else { return }
            let offset = grid.layOut(
                store.timeline, width: gridWidth, isWide: isWide, density: density, arrangement: arrangement,
                headingHeight: layoutRequest.headingHeight, minimumDayWidth: minimumDayWidth, keeping: pinchedAt)
            pinchedAt = 0
            if let day = visit.pendingDay {
                visit.pendingDay = nil
                scroll.scrollTo(y: headerHeight + grid.position(of: day))
            } else if restored != nil {
                showRestored()
            } else if offset != grid.offset {
                scroll.scrollTo(y: headerHeight + offset)
            }
        }

        private func showRestored() {
            if let restored { scroll.scrollTo(y: headerHeight + grid.position(of: restored)) }
        }

        private func show(_ day: LocalDay) {
            restored = nil
            if arrangement == .days {
                withAnimation(.snappy) { scroll.scrollTo(y: headerHeight + grid.position(of: day)) }
            } else {
                visit.pendingDay = day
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

        private func open(_ position: Int) { presenter.open(position, of: store, photos: photos) }

        /// Keeps the page at the photo in the viewer, so that closing it returns to its place.
        private func revealPhoto(at position: Int) {
            guard let (section, row) = grid.days.placement(of: position) else { return }
            let top = section.top + row.top
            if top < grid.offset || top + row.height > grid.offset + grid.viewport {
                scroll.scrollTo(y: max(0, headerHeight + top - (grid.viewport - row.height) / 2))
            }
        }

        private func toggle(_ position: Int, in day: PhotoDay) {
            guard let photo = store.photo(at: position) else { return }
            selection.set(!selection.contains(photo.id), [photo], on: day.date)
        }

        private func toggle(_ day: PhotoDay) {
            Task {
                let revision = store.revision
                let filters = request.filters
                let shouldSelect = !selection.contains(day)
                selection.begin()
                do {
                    let photos = try await store.readPhotos(at: day.positions)
                    guard selection.isActive, store.revision == revision, request.filters == filters,
                        photos.count == day.shapes.count
                    else { return }
                    selection.set(shouldSelect, photos, on: day.date)
                } catch {
                    errorMessage = error.localizedDescription
                }
            }
        }

        private func selectAll() {
            let days = store.timeline.days
            Task {
                do {
                    let all = try await store.readPhotos(at: 0..<store.timeline.total)
                    guard selection.isActive, all.count == days.last?.positions.upperBound else { return }
                    for day in days { selection.set(true, all[day.positions], on: day.date) }
                } catch {
                    errorMessage = error.localizedDescription
                }
            }
        }

        private func slide(_ phase: SlideGesture.Phase, to point: CGPoint) {
            switch phase {
            case .began:
                slide.begin(at: point, grid: grid, store: store, selection: selection)
            case .moved:
                slide.move(to: point, grid: grid, store: store, selection: selection) { offset in
                    scroll.scrollTo(y: headerHeight + offset)
                }
            case .ended:
                slide.end(selection: selection)
            }
        }

        // MARK: - Changes

        private func setFavorite(_ isFavorite: Bool, _ changed: [EntityThumbnail]) {
            for photo in changed { store.update(photo.id) { $0.isFavorite = isFavorite } }
            selection.update { $0.isFavorite = isFavorite }
            save { try await photos.service.setFavorite(isFavorite, photoIDs: changed.map(\.id)) }
        }

        private func setNsfw(_ isNsfw: Bool) {
            let changed = selection.photoIDs
            for id in changed { store.update(id) { $0.isNsfw = isNsfw } }
            selection.update { $0.isNsfw = isNsfw }
            save { try await photos.service.setNsfw(isNsfw, photoIDs: changed) }
        }

        private func removeFromAlbum(_ photoIDs: [UUID]) {
            guard let remove else { return }
            selection.end()
            save { try await remove(photoIDs) }
        }

        /// Photos are read again whether or not a change was saved, so the page never shows one that was not.
        private func save(_ change: @escaping () async throws -> Void) {
            Task {
                do {
                    try await change()
                } catch {
                    errorMessage = error.localizedDescription
                }
                photos.detail.onEntityMutated()
            }
        }

        private func finish(_ result: PhotoActionResult) {
            selection.end()
            if case .edited(let day) = result { visit.pendingDay = day }
            photos.detail.onEntityMutated()
        }
    }

    #if DEBUG
        #Preview("Photo Browser") {
            PhotosPreview { PhotoBrowser(photos: $0) { PhotoHeading(title: "Coast", facts: ["120"]) {} } }
        }
    #endif
#endif
