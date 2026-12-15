#if os(iOS) || os(macOS)
    import PDFKit
    import SwiftUI

    public struct PDFReaderView: View {
        @Environment(\.dismiss) private var dismiss
        @Environment(\.artworkPalette) private var artworkPalette
        @Environment(\.scenePhase) private var scenePhase
        @State private var document: PDFDocument?
        @State private var currentPage = 0
        @State private var layoutMode: PDFReaderLayoutMode
        @State private var pageLayout: PDFReaderPageLayout
        @State private var bookLayout: PDFReaderBookLayout
        @State private var recordedReadingDirection = PageReadingDirection.leftToRight
        @State private var fitMode = PDFReaderFitMode.page
        @State private var fitRequestID = 0
        @State private var outlineItems: [PDFReaderOutlineItem] = []
        @State private var presentedSheet: PDFReaderSheet?
        @State private var searchQuery = ""
        @State private var searchMatches: [PDFSelection] = []
        @State private var selectedSearchResult: Int?
        @State private var searchTask: Task<Void, Never>?
        @State private var searchGeneration = 0
        @State private var isSearching = false
        @State private var errorMessage: String?
        @State private var progressWriter: BookReaderProgressWriter
        /// Wider than tall, the reader reads like an open book, a left and a right page.
        @State private var isWideReader = false
        /// While iPhone Duo is folded like a book, the fold the spread's pages part around.
        @State private var bookFold: CGRect?

        private let command: BookReaderCommand
        private let useCase: DocumentReaderUseCase
        private let readingReportFormat: BookReadingReportFormat
        private let preferencesStore: ReaderPreferencesStore

        public init(
            book: EntityDetail,
            command: BookReaderCommand,
            service: any BookReaderServicing,
            readingReportFormat: BookReadingReportFormat = .legacyCursor,
            preferencesStore: ReaderPreferencesStore = .standard,
            writeBarrier: BookReaderWriteBarrier? = nil
        ) {
            self.command = command
            self.readingReportFormat = readingReportFormat
            self.preferencesStore = preferencesStore
            _pageLayout = State(initialValue: preferencesStore.loadPDFPageLayout())
            _bookLayout = State(initialValue: preferencesStore.loadPDFBookLayout(bookID: book.id))
            let readerUseCase = DocumentReaderUseCase(book: book, service: service)
            useCase = readerUseCase
            _layoutMode = State(
                initialValue: command == .resume
                    ? PDFReaderLayoutMode(readerMode: readerUseCase.progress?.mode)
                    : .continuous
            )
            _progressWriter = State(initialValue: BookReaderProgressWriter(service: service, barrier: writeBarrier))
        }

        public var body: some View {
            readerNavigation
                .prismediaScreenBackground(palette: artworkPalette)
                .sheet(item: $presentedSheet) { sheet in
                    readerSheet(sheet)
                }
                .task {
                    await load()
                    guard document != nil else { return }
                    progressWriter.beginActivity(bookID: useCase.book.id)
                    await runActivityHeartbeats()
                }
                .onChange(of: currentPage) { _, _ in saveProgress() }
                .onChange(of: layoutMode) { _, _ in saveProgress() }
                .onChange(of: pageLayout) { _, layout in preferencesStore.save(layout) }
                .onChange(of: bookLayout) { _, layout in
                    preferencesStore.save(layout, bookID: useCase.book.id)
                }
                .onChange(of: searchQuery) { _, query in
                    guard query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
                    searchMatches = []
                    selectedSearchResult = nil
                }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active {
                        progressWriter.beginActivity(bookID: useCase.book.id)
                    } else {
                        saveProgress(stoppingActivity: true)
                        Task { await progressWriter.flush() }
                    }
                }
                .onDisappear {
                    searchTask?.cancel()
                    saveProgress(stoppingActivity: true)
                    Task { await progressWriter.flush() }
                }
                .accessibilityIdentifier("pdf-reader.content")
        }

        @ViewBuilder
        private var readerNavigation: some View {
            #if os(macOS)
                readerPage
            #else
                NavigationStack { readerPage }
            #endif
        }

        private var readerPage: some View {
            content
                .navigationTitle(useCase.book.title)
                .prismediaInlineNavigationTitle()
                .toolbar {
                    #if os(iOS)
                        ToolbarItem(placement: .cancellationAction) {
                            ReaderCloseButton(accessibilityPrefix: "pdf-reader", action: close)
                        }
                    #endif
                    if let document {
                        ToolbarItemGroup(placement: .primaryAction) {
                            tableOfContentsButton
                            searchButton
                            viewOptionsButton
                        }
                        ReaderPageNavigationToolbar(
                            status: readerProgressStatus(for: document),
                            accessibilityPrefix: "pdf-reader",
                            canGoPrevious: currentPage > 0,
                            canGoNext: showsSpread
                                ? spread(for: document).hasNextPage(from: currentPage)
                                : currentPage < document.contentPageCount - 1,
                            readsRightToLeft: readsRightToLeft,
                            onOpenContents: openContents,
                            onPrevious: showPreviousPage,
                            onNext: showNextPage
                        )
                    }
                }
        }

        @ViewBuilder
        private var content: some View {
            if let document {
                // Give PDFKit its viewport before restoring the bookmark. A zero-sized
                // continuous view initially reports the cover as the current page.
                GeometryReader { viewport in
                    PDFKitDocumentView(
                        document: document,
                        initialSize: viewport.size,
                        pageIndex: currentPage,
                        layoutMode: layoutMode,
                        fitMode: fitMode,
                        fitRequestID: fitRequestID,
                        highlightedSelection: selectedSelection,
                        isSwipeDownEnabled: canSwipeDownToDismiss,
                        onPageChanged: { currentPage = $0 },
                        onSwipeDown: close,
                        showsSpread: showsSpread,
                        firstPageIsCover: bookLayout.firstPageIsCover,
                        readsRightToLeft: readsRightToLeft,
                        spreadGap: bookFold?.width ?? 0,
                        onSpreadStep: { step in step > 0 ? showNextPage() : showPreviousPage() }
                    )
                }
                // A spread spans the whole display, so the gap between its pages
                // falls on the centre, where iPhone Duo folds.
                .ignoresSafeArea(.container, edges: showsSpread ? .horizontal : [])
                .onGeometryChange(for: Bool.self) { $0.size.width > $0.size.height } action: {
                    isWideReader = $0
                }
                .onBookFoldChange { bookFold = $0 }
                .accessibilityLabel("PDF reader")
                .accessibilityValue("Page \(currentPage + 1) of \(document.contentPageCount)")
                .accessibilityIdentifier("pdf-reader.page")
            } else if let errorMessage {
                ContentUnavailableView {
                    Label("Couldn’t Open PDF", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(errorMessage)
                } actions: {
                    Button("Try Again") { Task { await load() } }
                }
            } else {
                PrismediaLoadingView("Opening PDF…")
            }
        }

        private func load() async {
            document = nil
            outlineItems = []
            clearSearch()
            errorMessage = nil
            do {
                let data = try await useCase.loadSourceData()
                guard !Task.isCancelled else { return }
                let loaded = try PDFDocumentLoader().load(data: data)
                let locations = (0..<loaded.pageCount).map(String.init)
                switch command {
                case .read:
                    currentPage = 0
                case .resume:
                    currentPage = DocumentReaderProgressMapper.initialIndex(
                        progress: useCase.progress?.readingPosition, locations: locations
                    )
                case .page(let index):
                    currentPage = max(0, min(index, loaded.contentPageCount - 1))
                }
                outlineItems = PDFOutlineBuilder().items(in: loaded)
                recordedReadingDirection = loaded.recordedReadingDirection
                document = loaded
            } catch is CancellationError {
                return
            } catch {
                errorMessage = error.localizedDescription
            }
        }

        private func saveProgress(stoppingActivity: Bool = false) {
            guard let document else { return }
            let request = DocumentReaderProgressMapper.request(
                bookID: useCase.book.id,
                index: currentPage,
                total: document.contentPageCount,
                unit: .page,
                mode: layoutMode.readerMode,
                location: nil,
                modality: readingReportFormat.modality
            )
            progressWriter.queue(
                bookID: useCase.book.id,
                request: request,
                stoppingActivity: stoppingActivity
            )
        }

        private func runActivityHeartbeats() async {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(15))
                guard !Task.isCancelled else { return }
                saveProgress()
            }
        }

        private var tableOfContentsButton: some View {
            Button("Table of Contents", systemImage: "list.bullet.indent", action: openContents)
                .prismediaToolbarActionLabelStyle()
                .accessibilityIdentifier("pdf-reader.table-of-contents")
        }

        private func openContents() {
            presentedSheet = .contents
        }

        private var searchButton: some View {
            Button("Search", systemImage: "magnifyingglass") {
                presentedSheet = .search
            }
            .prismediaToolbarActionLabelStyle()
            .accessibilityIdentifier("pdf-reader.search")
        }

        private var viewOptionsButton: some View {
            Button("View Options", systemImage: "textformat.size") {
                presentedSheet = .viewOptions
            }
            .prismediaToolbarActionLabelStyle()
            .accessibilityLabel("PDF view options")
            .accessibilityValue(layoutMode.label)
        }

        @ViewBuilder
        private func readerSheet(_ sheet: PDFReaderSheet) -> some View {
            switch sheet {
            case .contents:
                PDFTableOfContentsView(
                    items: outlineItems,
                    currentPage: currentPage,
                    onSelect: selectPage
                )
            case .search:
                PDFReaderSearchPanel(
                    query: $searchQuery,
                    selectedResult: selectedSearchResult,
                    resultCount: searchMatches.count,
                    isSearching: isSearching,
                    onSearch: performSearch,
                    onPrevious: showPreviousSearchResult,
                    onNext: showNextSearchResult
                )
            case .viewOptions:
                PDFReaderViewOptionsSheet(
                    layoutMode: $layoutMode,
                    pageLayout: $pageLayout,
                    bookLayout: $bookLayout,
                    fitMode: fitMode,
                    onSelectFitMode: requestFit
                )
            }
        }

        private var selectedSelection: PDFSelection? {
            guard let selectedSearchResult,
                searchMatches.indices.contains(selectedSearchResult)
            else { return nil }
            return searchMatches[selectedSearchResult]
        }

        private var canSwipeDownToDismiss: Bool {
            #if os(iOS)
                return layoutMode == .paged
                    && presentedSheet == nil
            #else
                return false
            #endif
        }

        private func readerProgressStatus(for document: PDFDocument) -> ReaderProgressStatus {
            ReaderProgressStatus(
                title: useCase.book.title,
                counterText: "\(currentPage + 1) / \(document.contentPageCount)",
                accessibilityLabel:
                    "\(useCase.book.title), page \(currentPage + 1) of \(document.contentPageCount)"
            )
        }

        /// Two-page spreads on iOS, in either layout: by the reader's shape under
        /// Automatic, or as the page layout setting says.
        private var showsSpread: Bool {
            #if os(iOS)
                pageLayout.showsSpread(isWide: isWideReader)
            #else
                false
            #endif
        }

        private func spread(for document: PDFDocument) -> PDFReaderSpread {
            PDFReaderSpread(
                pageCount: document.contentPageCount,
                firstPageIsCover: bookLayout.firstPageIsCover
            )
        }

        /// Whether pages turn from right to left: the reader's choice for this book, or the
        /// direction the file records.
        private var readsRightToLeft: Bool {
            #if os(iOS)
                bookLayout.readingDirection.readsRightToLeft(recorded: recordedReadingDirection)
            #else
                false
            #endif
        }

        private func showPreviousPage() {
            guard let document else { return }
            currentPage = showsSpread
                ? spread(for: document).previousPage(from: currentPage)
                : max(0, currentPage - 1)
        }

        private func showNextPage() {
            guard let document else { return }
            currentPage = showsSpread
                ? spread(for: document).nextPage(from: currentPage)
                : min(document.contentPageCount - 1, currentPage + 1)
        }

        private func selectPage(_ pageIndex: Int) {
            guard let document else { return }
            currentPage = max(0, min(pageIndex, document.contentPageCount - 1))
        }

        private func requestFit(_ mode: PDFReaderFitMode) {
            fitMode = mode
            fitRequestID &+= 1
        }

        private func performSearch() {
            guard let document else { return }
            searchTask?.cancel()
            searchGeneration &+= 1
            let generation = searchGeneration
            let query = searchQuery
            isSearching = true
            searchTask = Task {
                let matches = await PDFTextSearchService().matches(in: document, query: query)
                guard !Task.isCancelled, generation == searchGeneration, query == searchQuery else { return }
                searchMatches = matches
                selectedSearchResult = searchMatches.isEmpty ? nil : 0
                showSelectedSearchResult()
                isSearching = false
                searchTask = nil
            }
        }

        private func showPreviousSearchResult() {
            selectedSearchResult = PDFSearchResultNavigation.previousIndex(
                current: selectedSearchResult,
                count: searchMatches.count
            )
            showSelectedSearchResult()
        }

        private func showNextSearchResult() {
            selectedSearchResult = PDFSearchResultNavigation.nextIndex(
                current: selectedSearchResult,
                count: searchMatches.count
            )
            showSelectedSearchResult()
        }

        private func showSelectedSearchResult() {
            guard let document,
                let selection = selectedSelection,
                let page = selection.pages.first
            else { return }
            currentPage = document.contentIndex(for: page)
        }

        private func clearSearch() {
            searchTask?.cancel()
            searchTask = nil
            searchGeneration &+= 1
            isSearching = false
            searchQuery = ""
            searchMatches = []
            selectedSearchResult = nil
        }

        private func close() {
            BookReaderDismissalService().close(
                prepare: { saveProgress(stoppingActivity: true) },
                dismiss: { dismiss() },
                flush: { await progressWriter.flush() }
            )
        }
    }

    #if DEBUG
        #Preview("PDF Reader · Invalid Fixture") {
            let book = EntityDetail(
                id: ComicReaderPreviewData.installmentID,
                kind: .book,
                title: "Signal in the Static",
                parentEntityID: nil,
                sortOrder: nil,
                hasSourceMedia: true,
                capabilities: [.bookMetadata(.init(bookType: "book", format: .pdf))],
                childrenByKind: [],
                relationships: []
            )
            PDFReaderView(
                book: book,
                command: .read,
                service: ComicReaderPreviewData.service,
                preferencesStore: .disabled
            )
        }
    #endif
#endif
