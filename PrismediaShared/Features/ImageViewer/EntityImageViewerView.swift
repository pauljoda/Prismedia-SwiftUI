import SwiftUI

public struct EntityImageViewerView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var contentLoader: EntityMediaContentLoader
    @State private var exportStore: EntityImageExportStore
    @State private var chrome = EntityImageViewerChromeState()
    @State private var chromeTask: Task<Void, Never>?
    @State private var metadataLink: EntityLink?
    @State private var consumptionReporter: EntityConsumptionReporter
    @GestureState private var dismissDragTranslation = CGSize.zero

    #if os(tvOS)
        @State private var playing = false
    #endif

    private let session: EntityImageViewerSession
    private let initialDetail: EntityDetail?
    private let dependencies: EntityDetailDependencies

    public init(
        session: EntityImageViewerSession,
        initialDetail: EntityDetail? = nil,
        dependencies: EntityDetailDependencies
    ) {
        self.init(
            session: session,
            initialDetail: initialDetail,
            dependencies: dependencies,
            exportStore: EntityImageExportStore()
        )
    }

    private init(
        session: EntityImageViewerSession,
        initialDetail: EntityDetail?,
        dependencies: EntityDetailDependencies,
        exportStore: EntityImageExportStore
    ) {
        self.session = session
        self.initialDetail = initialDetail
        self.dependencies = dependencies
        _contentLoader = State(
            initialValue: EntityMediaContentLoader(
                detailLoader: dependencies.detailLoader,
                sourceLoader: dependencies.imageSourceLoader,
                retainedItems: session.currentEntityID.map {
                    session.sequence.preloadItems(around: $0)
                } ?? [],
                initialDetails: initialDetail.map { [$0] } ?? []
            )
        )
        _exportStore = State(initialValue: exportStore)
        _consumptionReporter = State(
            initialValue: EntityConsumptionReporter(service: dependencies.consumptionService)
        )
    }

    #if DEBUG
        init(
            previewSession session: EntityImageViewerSession,
            initialDetail: EntityDetail? = nil,
            dependencies: EntityDetailDependencies
        ) {
            self.init(
                session: session,
                initialDetail: initialDetail,
                dependencies: dependencies,
                exportStore: EntityImageExportStore(previewDisabled: true)
            )
        }
    #endif

    public var body: some View {
        #if os(iOS)
            viewerContent
                .suppressesMusicMiniPlayer()
                .navigationBarBackButtonHidden(true)
                .toolbarBackground(.hidden, for: .navigationBar, .bottomBar)
                .toolbarVisibility(
                    chrome.isVisible ? .visible : .hidden,
                    for: .navigationBar, .bottomBar
                )
                .toolbarVisibility(.hidden, for: .tabBar)
                .statusBarHidden(!chrome.isVisible)
        #elseif os(macOS)
            viewerContent
                .suppressesMusicMiniPlayer()
                .toolbarVisibility(chrome.isVisible ? .visible : .hidden)
        #elseif os(tvOS)
            viewerContent
                .toolbarVisibility(.hidden, for: .tabBar)
                .focusable()
                .focusEffectDisabled()
                .onMoveCommand { direction in
                    guard direction == .left || direction == .right else { return }
                    playing = false
                    moveCommand(direction)
                    revealPosition()
                }
                .onPlayPauseCommand {
                    guard session.sequence.items.count > 1 else { return }
                    playing.toggle()
                    revealPosition()
                }
                .onTapGesture(perform: contentTapped)
                .task(id: playing && scenePhase == .active ? session.currentEntityID : nil) {
                    guard playing, scenePhase == .active else { return }
                    do { try await Task.sleep(for: .seconds(6)) } catch { return }
                    let previous = session.currentEntityID
                    move(.next)
                    if previous == session.currentEntityID {
                        playing = false
                        revealPosition()
                    }
                }
                .overlay(alignment: .bottom) {
                    if chrome.isVisible { televisionCaption }
                }
        #else
            viewerContent
        #endif
    }

    private var viewerContent: some View {
        GeometryReader { viewport in
            ZStack {
                Color.black.ignoresSafeArea()
                #if os(tvOS)
                    if let item = session.currentItem {
                        mediaPage(item)
                            .frame(width: viewport.size.width, height: viewport.size.height)
                            .id(item.id)
                    }
                #else
                    pager(viewportSize: viewport.size)
                #endif
            }
        }
        .ignoresSafeArea()
        #if os(iOS) || os(macOS)
            .toolbar {
                EntityImageViewerToolbar(
                    title: session.currentItem?.title ?? "Image",
                    positionLabel: positionLabel,
                    onClose: dismiss.callAsFunction,
                    onOpenDetails: openDetails
                )
            }
        #endif
        .overlay { keyboardNavigation }
        .offset(y: dismissOffset)
        .scaleEffect(dismissScale)
        #if !os(tvOS)
            .simultaneousGesture(dismissGesture)
            .overlay(alignment: .bottom) {
                if chrome.isVisible, session.sequence.items.count > 1 {
                    EntityImageFilmstrip(session: session) { interacting in
                        if interacting {
                            chromeTask?.cancel()
                        } else {
                            scheduleChromeHide()
                        }
                    }
                    .background {
                        LinearGradient(
                            colors: [.clear, PrismediaColor.background.opacity(0.75)],
                            startPoint: .top, endPoint: .bottom
                        )
                        .ignoresSafeArea(edges: .bottom)
                        .allowsHitTesting(false)
                    }
                    .transition(.opacity)
                }
            }
            .onChange(of: voiceOverEnabled) { scheduleChromeHide() }
        #endif
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Image viewer")
        .accessibilityValue(positionLabel)
        .accessibilityAdjustableAction(moveAccessibility)
        .accessibilityIdentifier("image-viewer")
        .task(id: session.currentEntityID) {
            guard let currentEntityID = session.currentEntityID else { return }
            consumptionReporter.open(id: currentEntityID, active: false)
            await session.loadNextPageIfNeeded()
            guard !Task.isCancelled else { return }
            await contentLoader.prepare(
                activeEntityID: currentEntityID,
                sequence: session.sequence
            )
            guard !Task.isCancelled else { return }
            if scenePhase == .active { consumptionReporter.resume() }
        }
        .task {
            scheduleChromeHide()
            while !Task.isCancelled {
                do {
                    try await Task.sleep(for: .seconds(15))
                } catch {
                    break
                }
                consumptionReporter.heartbeat()
            }
        }
        .onChange(of: session.currentEntityID) {
            chrome.pageChanged()
            scheduleChromeHide()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                consumptionReporter.resume()
            } else {
                consumptionReporter.pause()
            }
        }
        .onDisappear {
            chromeTask?.cancel()
            consumptionReporter.close()
            Task {
                await consumptionReporter.flush()
                await exportStore.removeAll()
            }
        }
        .prismediaEntityDestination(item: $metadataLink, dependencies: dependencies)
    }

    private func mediaPage(_ item: EntityThumbnail) -> some View {
        EntityImageViewerPage(
            item: item,
            initialDetail: item.id == initialDetail?.id ? initialDetail : nil,
            contentLoader: contentLoader,
            exportStore: exportStore,
            isActive: item.id == session.currentEntityID,
            showsControls: chrome.isVisible
        )
    }

    #if os(tvOS)
        private func revealPosition() {
            if !chrome.isVisible { chrome.contentTapped() }
            scheduleChromeHide()
        }

        private var televisionCaption: some View {
            HStack(spacing: PrismediaSpacing.extraLarge) {
                Text(session.currentItem?.title ?? "Image")
                    .font(.headline)
                Spacer()
                if session.sequence.items.count > 1 {
                    Label(playing ? "Pause slideshow" : "Play slideshow", systemImage: "playpause.fill")
                        .font(.caption)
                        .foregroundStyle(PrismediaColor.textSecondary)
                    Text(positionLabel)
                        .font(.callout.monospacedDigit())
                        .fixedSize()
                }
            }
            .foregroundStyle(PrismediaColor.onMedia)
            .padding(.horizontal, PrismediaLayout.televisionContentInset)
            .padding(.bottom, PrismediaSpacing.section)
            .padding(.top, PrismediaLayout.televisionContentInset)
            .background {
                LinearGradient(colors: [.clear, PrismediaColor.background.opacity(0.85)], startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea()
            }
            .allowsHitTesting(false)
        }
    #endif

    private func pager(viewportSize: CGSize) -> some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 0) {
                ForEach(session.sequence.items) { item in
                    mediaPage(item)
                    .frame(width: viewportSize.width, height: viewportSize.height)
                    .contentShape(Rectangle())
                    .onTapGesture(perform: contentTapped)
                    .id(item.id)
                }
            }
            .scrollTargetLayout()
        }
        .scrollIndicators(.hidden)
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: currentEntityIDBinding)
        .scrollDisabled(session.sequence.items.count < 2)
        .frame(width: viewportSize.width, height: viewportSize.height)
        #if os(macOS) || os(tvOS)
            .onMoveCommand(perform: moveCommand)
        #endif
    }

    @ViewBuilder
    private var keyboardNavigation: some View {
        #if !os(tvOS)
            HStack {
                Button("Previous Image") { move(.previous) }
                    .keyboardShortcut(.leftArrow, modifiers: [])
                Button("Next Image") { move(.next) }
                    .keyboardShortcut(.rightArrow, modifiers: [])
            }
            .frame(width: 1, height: 1)
            .opacity(0.001)
            .accessibilityHidden(true)
        #endif
    }

    private var currentEntityIDBinding: Binding<UUID?> {
        let session = session
        return Binding(
            get: { session.currentEntityID },
            set: { entityID in
                guard let entityID else { return }
                session.select(entityID)
            }
        )
    }

    private var positionLabel: String {
        guard let currentEntityID = session.currentEntityID else { return "" }
        guard let index = session.sequence.index(of: currentEntityID) else { return "" }
        return "\(index + 1) of \(session.sequence.items.count)"
    }

    private func moveAccessibility(_ direction: AccessibilityAdjustmentDirection) {
        switch direction {
        case .increment:
            move(.next)
        case .decrement:
            move(.previous)
        @unknown default:
            break
        }
    }

    private func move(_ direction: EntityImageViewerPagingDirection) {
        guard let currentEntityID = session.currentEntityID else { return }
        let paging = EntityImageViewerPaging(entityIDs: session.sequence.items.map(\.id))
        guard let destination = paging.destination(from: currentEntityID, direction: direction)
        else { return }
        withAnimation(reduceMotion ? nil : .snappy) { session.select(destination) }
    }

    #if os(macOS) || os(tvOS)
        private func moveCommand(_ direction: MoveCommandDirection) {
            switch direction {
            case .left: move(.previous)
            case .right: move(.next)
            default: break
            }
        }
    #endif

    private func contentTapped() {
        withAnimation(.easeOut(duration: 0.2)) { chrome.contentTapped() }
        scheduleChromeHide()
    }

    private func scheduleChromeHide() {
        chromeTask?.cancel()
        guard chrome.shouldScheduleHide, !voiceOverEnabled else { return }
        chromeTask = Task { @MainActor in
            try? await Task.sleep(for: EntityImageViewerChromeState.autoHideDelay)
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.2)) { chrome.hide() }
            chromeTask = nil
        }
    }

    private func openDetails() {
        guard let currentItem = session.currentItem else { return }
        chromeTask?.cancel()
        metadataLink = EntityLink(thumbnail: currentItem, intent: .metadata)
    }

    private var dismissOffset: CGFloat {
        EntityImageViewerDismissPolicy.interactiveOffset(for: dismissDragTranslation)
    }

    private var dismissScale: CGFloat {
        1 - min(dismissOffset / 2_400, 0.04)
    }

    #if !os(tvOS)
        private var dismissGesture: some Gesture {
            DragGesture(minimumDistance: 12)
                .updating($dismissDragTranslation) { value, state, _ in
                    state = CGSize(
                        width: 0,
                        height: EntityImageViewerDismissPolicy.interactiveOffset(
                            for: value.translation
                        )
                    )
                }
                .onEnded { value in
                    guard
                        EntityImageViewerDismissPolicy.shouldDismiss(
                            translation: value.translation,
                            predictedEndTranslation: value.predictedEndTranslation
                        )
                    else { return }
                    dismiss()
                }
        }
    #endif
}

#if DEBUG
    #Preview("Image Viewer · Sequence") {
        @Previewable @State var session = EntityImageViewerSession(
            selected: EntityImageViewerPreviewData.items[0],
            sequence: EntityMediaSequence(items: EntityImageViewerPreviewData.items)
        )
        let loader = EntityMediaPreviewLoader(
            details: EntityImageViewerPreviewData.details
        )
        PreviewShell(signedIn: true) {
            EntityImageViewerView(
                previewSession: session,
                initialDetail: EntityImageViewerPreviewData.details[EntityImageViewerPreviewData.firstID],
                dependencies: EntityDetailDependencies(
                    detailLoader: loader,
                    mutator: nil,
                    collectionItemsLoader: nil,
                    readerService: nil,
                    videoPlaybackService: nil,
                    onEntityMutated: {},
                    imageSourceLoader: loader
                )
            )
        }
    }

    #Preview("Image Viewer · Loading") {
        @Previewable @State var session = EntityImageViewerSession(
            selected: EntityImageViewerPreviewData.items[0]
        )
        let loader = EntityMediaPreviewLoader(
            details: EntityImageViewerPreviewData.details,
            delayMilliseconds: 10_000
        )
        PreviewShell(signedIn: true) {
            EntityImageViewerView(
                previewSession: session,
                dependencies: EntityDetailDependencies(
                    detailLoader: loader,
                    mutator: nil,
                    collectionItemsLoader: nil,
                    readerService: nil,
                    videoPlaybackService: nil,
                    onEntityMutated: {},
                    imageSourceLoader: loader
                )
            )
        }
    }

    #Preview("Image Viewer · Error") {
        @Previewable @State var session = EntityImageViewerSession(
            selected: EntityImageViewerPreviewData.items[0]
        )
        let loader = EntityMediaPreviewLoader(
            details: [:],
            failure: URLError(.notConnectedToInternet)
        )
        PreviewShell(signedIn: true) {
            EntityImageViewerView(
                previewSession: session,
                dependencies: EntityDetailDependencies(
                    detailLoader: loader,
                    mutator: nil,
                    collectionItemsLoader: nil,
                    readerService: nil,
                    videoPlaybackService: nil,
                    onEntityMutated: {},
                    imageSourceLoader: loader
                )
            )
        }
    }

    #Preview("Image Viewer · Accessibility Type") {
        @Previewable @State var session = EntityImageViewerSession(
            selected: EntityImageViewerPreviewData.items[0],
            sequence: EntityMediaSequence(items: EntityImageViewerPreviewData.items)
        )
        let loader = EntityMediaPreviewLoader(
            details: EntityImageViewerPreviewData.details
        )
        PreviewShell(signedIn: true) {
            EntityImageViewerView(
                previewSession: session,
                dependencies: EntityDetailDependencies(
                    detailLoader: loader,
                    mutator: nil,
                    collectionItemsLoader: nil,
                    readerService: nil,
                    videoPlaybackService: nil,
                    onEntityMutated: {},
                    imageSourceLoader: loader
                )
            )
            .environment(\.dynamicTypeSize, .accessibility3)
        }
    }
#endif
