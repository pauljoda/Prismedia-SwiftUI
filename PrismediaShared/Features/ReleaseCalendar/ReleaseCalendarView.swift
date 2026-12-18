import SwiftUI

#if os(iOS) || os(macOS)
    struct ReleaseCalendarView: View {
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @Environment(\.horizontalSizeClass) private var horizontalSizeClass
        let loader: any ReleaseCalendarLoading
        let navigationPath: Binding<[EntityLink]>
        @Binding var selection: ReleaseCalendarSelection
        var acquisitionService: (any EntityAcquisitionServicing)?
        var requestService: (any RequestActivityServicing)?

        @State private var monthNavigationDirection = 1
        @State private var cache: [DateInterval: [ReleaseCalendarEvent]] = [:]
        @State private var loadID = UUID()
        @State private var errorMessage: String?
        // Scope scrolling to the agenda. The date index uses the same day identifiers.
        @State private var agendaJump = UUID()
        @State private var requestID: UUID?
        @State private var monitorStates: [UUID: EntityMonitorState] = [:]
        @State private var isMonitoring = false
        @State private var mutationError: String?
        #if os(iOS)
            @GestureState private var isMonthSwipeActive = false
            @State private var eventActivationSuppressedUntil = Date.distantPast
        #endif

        var body: some View {
            let schedule = ReleaseCalendarSchedule(events, selection: selection)
            Group {
                if usesDayPane {
                    PrismediaArrangedPanes {
                        ScrollView { controls(schedule) }
                            .scrollBounceBehavior(.basedOnSize)
                    } secondary: {
                        ScrollViewReader { proxy in
                            ScrollView { agenda(schedule) }
                                .id(interval)
                                .onChange(of: agendaJump) {
                                    withAnimation(monthNavigationAnimation) {
                                        proxy.scrollTo(schedule.focusedDay, anchor: .top)
                                    }
                                }
                        }
                    }
                } else {
                    ScrollView {
                        controls(schedule)
                        agenda(schedule)
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            #if os(iOS)
                .simultaneousGesture(monthSwipeGesture)
            #endif
            .navigationTitle("Release Calendar")
            .prismediaInlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    PrismediaToolbarActionButton("Today", systemImage: "calendar.badge.clock") {
                        selection.anchor = .now
                        selection.selectedDay = Calendar.current.startOfDay(for: .now)
                    }
                }
            }
            .prismediaScreenBackground()
            .task(id: interval) { await load() }
            .refreshable { await load(refresh: true) }
            .sheet(isPresented: Binding(
                get: { requestID != nil },
                set: { if !$0 { requestID = nil } }
            ), onDismiss: { Task { await load(refresh: true) } }) {
                if let requestService, let requestID {
                    RequestActivityAcquisitionDetailView(acquisitionID: requestID, service: requestService)
                        #if os(iOS)
                        .presentationSizing(.page)
                        #endif
                }
            }
            .alert("Unable to Monitor", isPresented: Binding(
                get: { mutationError != nil },
                set: { if !$0 { mutationError = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(mutationError ?? "")
            }
        }

        private func controls(_ schedule: ReleaseCalendarSchedule) -> some View {
            VStack(spacing: PrismediaSpacing.medium) {
                ReleaseCalendarFilters(selection: $selection, events: events)
                ReleaseCalendarMonthHeader(
                    period: selection.period, anchor: selection.anchor, interval: interval,
                    isDisabled: false, onMove: move
                )
                ReleaseCalendarNavigator(
                    selection: selection, schedule: schedule, showsIndex: usesDayPane
                ) { day in
                    guard eventActivationAllowed else { return }
                    selection.selectedDay = day
                    if selection.period == .upcoming {
                        agendaJump = UUID()
                    }
                }
                .allowsHitTesting(calendarContentAllowsHitTesting)
                .id(interval)
                .transition(monthTransition)
            }
            .padding(.horizontal, PrismediaSpacing.large)
            .padding(.top, PrismediaSpacing.medium)
            .padding(.bottom, usesDayPane ? PrismediaSpacing.large : 0)
        }

        private func agenda(_ schedule: ReleaseCalendarSchedule) -> some View {
            LazyVStack(alignment: .leading, spacing: PrismediaSpacing.large) {
                if let errorMessage {
                    ContentUnavailableView {
                        Label("Unable to Load Calendar", systemImage: "exclamationmark.triangle")
                    } description: {
                        Text(errorMessage)
                    } actions: {
                        PrismediaButton("Try Again", systemImage: "arrow.clockwise") {
                            Task { await load(refresh: true) }
                        }
                    }
                }
                if cache[interval] != nil {
                    if schedule.days.isEmpty && schedule.undated.isEmpty && schedule.byDay[schedule.focusedDay] == nil {
                        emptyState
                    } else {
                        let upcoming = selection.period == .upcoming
                        let days = upcoming ? schedule.days : [schedule.focusedDay]
                        ForEach(days, id: \.self) { day in
                            section(day.formatted(date: .complete, time: .omitted), events: schedule.byDay[day] ?? [])
                                .id(day)
                        }
                        ForEach(schedule.undated.keys.sorted(), id: \.self) { value in
                            let events = schedule.undated[value] ?? []
                            section(estimateTitle(events), events: events)
                        }
                    }
                } else if errorMessage == nil {
                    PrismediaLoadingView("Loading releases…")
                }
            }
            .allowsHitTesting(calendarContentAllowsHitTesting)
            .padding(PrismediaSpacing.large)
        }

        private var emptyState: some View {
            ContentUnavailableView {
                Label(selection.isFiltered ? "No Matching Releases" : "No Releases", systemImage: "calendar")
            } description: {
                Text(selection.isFiltered ? "Try another title or remove the filters." : "No requested or monitored titles have dates in this period.")
            } actions: {
                if selection.isFiltered {
                    PrismediaButton("Clear Filters", systemImage: "xmark") { selection.clearFilters() }
                }
            }
            .accessibilityIdentifier("release-calendar.empty")
        }

        private func section(_ title: String, events: [ReleaseCalendarEvent]) -> some View {
            var requestAction: ((UUID) -> Void)?
            if requestService != nil { requestAction = { id in showRequest(id) } }
            var monitorAction: ((EntityMonitorState) -> Void)?
            if !isMonitoring { monitorAction = { state in monitor(state) } }
            return ReleaseCalendarDayPane(
                title: title, events: events, onOpen: { event in open(event) },
                onRequest: requestAction, monitorStates: monitorStates, onMonitor: monitorAction
            )
        }

        private func estimateTitle(_ events: [ReleaseCalendarEvent]) -> String {
            guard let event = events.first,
                let date = ReleaseCalendarDatePolicy.date(from: event.date)
            else { return "Date to be announced" }
            if event.precision == .year { return "\(date.formatted(.dateTime.year())) · Date to be announced" }
            return "\(date.formatted(.dateTime.month(.wide).year())) · Day to be announced"
        }

        private var events: [ReleaseCalendarEvent] { cache[interval] ?? [] }
        private var interval: DateInterval { selection.period.interval(containing: selection.anchor) }

        private var usesDayPane: Bool {
            #if os(macOS)
                true
            #else
                horizontalSizeClass == .regular
            #endif
        }

        private func move(_ offset: Int) {
            monthNavigationDirection = offset
            withAnimation(monthNavigationAnimation) {
                selection.anchor = selection.period.shifted(selection.anchor, by: offset)
                selection.selectedDay = nil
            }
        }

        private func showRequest(_ id: UUID) {
            guard eventActivationAllowed else { return }
            requestID = id
        }

        private func monitor(_ state: EntityMonitorState) {
            guard let acquisitionService, !isMonitoring, eventActivationAllowed else { return }
            isMonitoring = true
            Task {
                defer { isMonitoring = false }
                do {
                    if let monitor = state.monitor {
                        try await acquisitionService.resumeMonitor(id: monitor.id)
                    } else {
                        try await acquisitionService.startMonitor(entityID: state.entityID)
                    }
                    await load(refresh: true)
                } catch {
                    mutationError = error.localizedDescription
                }
            }
        }

        private func open(_ event: ReleaseCalendarEvent) {
            guard eventActivationAllowed else { return }
            navigationPath.wrappedValue.append(
                ReleaseCalendarPresentationPolicy.entityLink(for: event)
            )
        }

        private var eventActivationAllowed: Bool {
            #if os(iOS)
                Date.now >= eventActivationSuppressedUntil
            #else
                true
            #endif
        }

        private var calendarContentAllowsHitTesting: Bool {
            #if os(iOS)
                !isMonthSwipeActive
            #else
                true
            #endif
        }

        private var monthNavigationAnimation: Animation {
            reduceMotion
                ? .easeInOut(duration: 0.16)
                : .smooth(duration: 0.28)
        }

        private var monthTransition: AnyTransition {
            guard !reduceMotion else { return .opacity }
            let insertionEdge: Edge = monthNavigationDirection > 0 ? .trailing : .leading
            let removalEdge: Edge = monthNavigationDirection > 0 ? .leading : .trailing
            return .asymmetric(
                insertion: .move(edge: insertionEdge).combined(with: .opacity),
                removal: .move(edge: removalEdge).combined(with: .opacity)
            )
        }

        #if os(iOS)
            private var monthSwipeGesture: some Gesture {
                DragGesture(minimumDistance: 30)
                    .updating($isMonthSwipeActive) { value, isActive, _ in
                        isActive = isHorizontalMonthSwipe(value)
                    }
                    .onChanged(handleMonthSwipeChange)
                    .onEnded(handleMonthSwipe)
            }

            private func handleMonthSwipeChange(_ value: DragGesture.Value) {
                guard isHorizontalMonthSwipe(value) else { return }
                eventActivationSuppressedUntil = Date.now.addingTimeInterval(0.2)
            }

            private func handleMonthSwipe(_ value: DragGesture.Value) {
                let horizontalDistance = value.translation.width
                let verticalDistance = value.translation.height
                if isHorizontalMonthSwipe(value) {
                    eventActivationSuppressedUntil = Date.now.addingTimeInterval(0.2)
                }
                if abs(horizontalDistance) >= 60,
                    abs(horizontalDistance) > abs(verticalDistance) * 1.2
                {
                    move(horizontalDistance < 0 ? 1 : -1)
                }
            }

            private func isHorizontalMonthSwipe(_ value: DragGesture.Value) -> Bool {
                let horizontalDistance = abs(value.translation.width)
                let verticalDistance = abs(value.translation.height)
                return horizontalDistance >= 12
                    && horizontalDistance > verticalDistance * 1.2
            }
        #endif

        /// Fetch the visible window first. Adjacent windows make swipes immediate
        /// and are discarded when they leave this three-period neighborhood.
        private func load(refresh: Bool = false) async {
            let revision = UUID()
            loadID = revision
            let target = interval
            let period = selection.period
            let neighbors = [-1, 1].map { period.interval(containing: period.shifted(selection.anchor, by: $0)) }
            errorMessage = nil
            monitorStates = [:]
            if refresh { cache = cache.filter { $0.key == target } }
            if refresh || cache[target] == nil {
                do {
                    let response = try await loader.releases(from: target.start, through: target.end)
                    guard !Task.isCancelled, loadID == revision, target == interval else { return }
                    cache[target] = response
                } catch {
                    guard !Task.isCancelled, loadID == revision, target == interval else { return }
                    errorMessage = error.localizedDescription
                    return
                }
            }
            cache = cache.filter { $0.key == target || neighbors.contains($0.key) }

            let ids = events.filter { $0.monitorID == nil && $0.hasSourceMedia != true && $0.awaitingSearch }.map(\.entityID)
            if !ids.isEmpty, let acquisitionService,
                let states = try? await acquisitionService.loadStates(entityIDs: ids) {
                guard !Task.isCancelled, loadID == revision, target == interval else { return }
                for state in states { monitorStates[state.entityID] = state }
            }
            let loader = loader
            await withTaskGroup(of: (DateInterval, [ReleaseCalendarEvent]?).self) { group in
                for range in neighbors where cache[range] == nil {
                    group.addTask {
                        (range, try? await loader.releases(from: range.start, through: range.end))
                    }
                }
                for await (range, events) in group {
                    guard !Task.isCancelled, loadID == revision, target == interval else { return }
                    cache[range] = events
                }
            }
        }
    }
#endif

#if DEBUG && (os(iOS) || os(macOS))
    #Preview("Release Calendar") {
        @Previewable @State var selection = ReleaseCalendarSelection(anchor: ReleaseCalendarPreviewFixtures.day)
        PreviewShell {
            NavigationStack {
                ReleaseCalendarView(
                    loader: PreviewReleaseCalendarLoader(),
                    navigationPath: .constant([]),
                    selection: $selection
                )
            }
        }
        .preferredColorScheme(.dark)
    }
#endif
