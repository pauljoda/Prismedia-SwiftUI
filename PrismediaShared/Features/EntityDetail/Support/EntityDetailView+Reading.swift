import Foundation

extension EntityDetailView {
    var currentEntityUsesNativeReader: Bool {
        guard case .content(let detail) = state.phase else { return false }
        return EntityReadingPolicy.supportsReading(detail)
    }

    func openReader(command: BookReaderCommand) {
        guard case .content(let detail) = state.phase,
            EntityReadingPolicy.supportsReading(detail),
            dependencies.readerService != nil
        else { return }
        if detail.kind == .comicSeries || detail.kind == .comicVolume {
            guard let target = readingState.comicContainer else { return }
            presentReader(detail: target.chapter, command: command)
            return
        }
        #if os(iOS) || os(macOS)
            if command == .resume, let opening = readingResumeOpening(for: detail) {
                presentBookReader(detail: detail, destination: opening.destination, command: opening.command)
                return
            }
        #endif
        let progress: EntityProgressCapability? = detail.capability(EntityProgressCapability.self)?.readingPosition
        readerPresentation = .init(
            detail: detail,
            command: command,
            initialEPUBLocation: command == .resume ? progress?.location : nil,
            initialEPUBUpdatedAt: command == .resume ? progress?.updatedAt : nil
        )
    }

    func loadReadingState(for detail: EntityDetail) async {
        guard readingService.isAvailable,
            EntityReadingPolicy.supportsReading(detail)
        else {
            readingState.reset()
            return
        }

        let request = readingState.beginLoad(entityID: detail.id)
        let outcome = await readingService.load(detail: detail)
        readingState.finishLoad(outcome, request: request)
    }

    func reloadReadingState() async {
        guard case .content(let detail) = state.phase,
            readingService.isAvailable,
            EntityReadingPolicy.supportsReading(detail)
        else {
            readingState.reset()
            return
        }

        let request = readingState.beginLoad(entityID: detail.id)
        let outcome = await readingService.reload(detailID: detail.id)
        readingState.finishLoad(outcome, request: request)
    }

    func startReadingOver(openReaderWhenReady: Bool = false) async {
        guard case .content(let detail) = state.phase,
            let request = readingState.beginMutation()
        else { return }

        let outcome = await readingService.startOver(
            detail: detail,
            readerMode: readingState.progressPresentation?.readerMode ?? readingState.manifest?.readerMode ?? .paged
        )
        guard readingState.finishMutation(outcome, request: request) else { return }

        dependencies.onEntityMutated()
        guard openReaderWhenReady else { return }

        if case .singleFile(let refreshedDetail) = outcome {
            presentReader(detail: refreshedDetail, command: .resume)
        } else if case .content(let manifest) = outcome, let chapter = manifest.chapters.first {
            presentReader(detail: chapter.detail, command: .read)
        } else {
            openReader(command: .read)
        }
    }

    func presentReader(detail: EntityDetail, command: BookReaderCommand) {
        guard dependencies.readerService != nil else { return }
        let progress: EntityProgressCapability? = detail.capability()
        readerPresentation = .init(
            detail: detail,
            command: command,
            initialEPUBLocation: command == .resume ? progress?.location : nil,
            initialEPUBUpdatedAt: command == .resume ? progress?.updatedAt : nil
        )
    }

    func presentReader(
        detail: EntityDetail,
        location: String,
        progression: Double? = nil,
        companionAudiobookBookID: UUID?,
        companionAudiobookTrackID: UUID?,
        companionAudiobookStartSeconds: Double = 0
    ) {
        guard dependencies.readerService != nil else { return }
        readerPresentation = .init(
            detail: detail,
            command: .read,
            initialEPUBLocation: location,
            initialEPUBProgression: progression,
            initialEPUBUpdatedAt: detail.capability(EntityProgressCapability.self)?.readingPosition.updatedAt,
            companionAudiobookBookID: companionAudiobookBookID,
            companionAudiobookTrackID: companionAudiobookTrackID,
            companionAudiobookStartSeconds: companionAudiobookStartSeconds
        )
    }

    func toggleReadingCompletion(_ status: MediaProgressStatus) async {
        guard case .content(let detail) = state.phase,
            let request = readingState.beginMutation()
        else { return }

        let outcome = await readingService.toggleCompletion(
            detail: detail,
            manifest: readingState.manifest,
            container: readingState.comicContainer,
            status: status
        )
        if readingState.finishMutation(outcome, request: request) {
            dependencies.onEntityMutated()
        }
    }

    func primaryActions(
        for detail: EntityDetail,
        fallback: [EntityDetailAction]
    ) -> [EntityDetailAction] {
        var actions = readingState.primaryActions(
            fallback: fallback,
            entityKind: detail.kind
        )

        let videoActions = videoPrimaryActions(for: detail)
        if !videoActions.isEmpty {
            actions.removeAll { $0.id == .play || $0.id == .resume }
            actions.insert(contentsOf: videoActions, at: 0)
        }

        #if os(iOS) || os(macOS)
            if detail.kind == .collection,
                dependencies.collectionItemsLoader != nil,
                case .content(let members) = collectionMembersState.phase,
                members.contains(where: MusicCollectionCatalogLoader.isAudioMember)
            {
                actions.append(
                    EntityDetailAction(
                        id: .audio,
                        title: "Open Playlist",
                        systemImage: "music.note.list",
                        isSelected: false,
                        isPrimary: true
                    )
                )
            }
        #endif

        if detail.bookFormat == .audio {
            actions.removeAll { $0.id == .read || $0.id == .resume }
        }

        #if os(iOS) || os(macOS)
            if let presentation = audiobookPresentation(for: detail) {
                actions.append(
                    EntityDetailAction(
                        id: .listen,
                        title: presentation.actionTitle,
                        systemImage: "headphones",
                        isSelected: musicPlayer.context?.playbackOwnerEntityID == detail.id,
                        isPrimary: true
                    )
                )
            }
            if hasCombinedProgressCard(for: detail) {
                actions.removeAll { action in
                    action.id == .read || action.id == .resume || action.id == .listen
                }
            }
        #endif
        return actions
    }

    func loadAudiobook(for detail: EntityDetail) async {
        #if os(iOS) || os(macOS)
            guard let baseProjection = AudiobookPlaybackProjection(detail: detail) else {
                audiobookProjection = nil
                refreshBookChapterRows(for: detail)
                isAudiobookLoading = false
                audiobookErrorMessage = nil
                return
            }

            audiobookProjection = baseProjection
            refreshBookChapterRows(for: detail)
            isAudiobookLoading = true
            let hydrated = await AudiobookQueueLoader(detailLoader: dependencies.detailLoader).load(detail: detail)
            guard case .content(let currentDetail) = state.phase,
                currentDetail.id == detail.id
            else { return }
            audiobookProjection = hydrated ?? baseProjection
            refreshBookChapterRows(for: currentDetail)
            isAudiobookLoading = false
        #else
            audiobookProjection = nil
            isAudiobookLoading = false
        #endif
    }

    func loadBookChapters(for detail: EntityDetail) async {
        #if os(iOS) || os(macOS)
            guard BookChapterContentsLoadPolicy.canLoad(detail),
                let bookContentsService
            else {
                readableBookChapters = []
                epubReadingProgressRanges = []
                areBookChaptersLoading = false
                bookChaptersErrorMessage = nil
                refreshBookChapterRows(for: detail)
                return
            }

            areBookChaptersLoading = true
            bookChaptersErrorMessage = nil
            defer { areBookChaptersLoading = false }
            do {
                let storedLocation = dependencies.readerLocatorStore.load(bookID: detail.id)
                let contents = try await bookContentsService.load(book: detail)
                guard case .content(let currentDetail) = state.phase,
                    currentDetail.id == detail.id
                else { return }
                readableBookChapters = contents.chapters
                epubReadingProgressRanges = contents.progressRanges
                refreshBookChapterRows(for: currentDetail)
                await promoteStoredEPUBProgressIfNeeded(
                    for: currentDetail,
                    storedLocation: storedLocation
                )
            } catch is CancellationError {
                return
            } catch {
                readableBookChapters = []
                epubReadingProgressRanges = []
                bookChaptersErrorMessage = error.localizedDescription
                refreshBookChapterRows(for: detail)
            }
        #else
            readableBookChapters = []
            mappedBookChapters = []
            epubReadingProgressRanges = []
            areBookChaptersLoading = false
            bookChaptersErrorMessage = nil
        #endif
    }

    #if os(iOS) || os(macOS)
        func promoteStoredEPUBProgressIfNeeded(
            for detail: EntityDetail,
            storedLocation: String?
        ) async {
            guard detail.bookFormat == .epub,
                bookAlignmentState.usesLegacyAlignment
                    || detail.capability(EntityProgressCapability.self)?.updatedAt == nil,
                let reader = dependencies.readerService,
                let request = EPUBStoredProgressPromotionResolver().request(
                    bookID: detail.id,
                    storedLocation: storedLocation,
                    ranges: epubReadingProgressRanges,
                    mode: readingState.manifest?.readerMode
                        ?? detail.capability(EntityProgressCapability.self)?.readingPosition.mode
                        ?? .paged,
                    progress: detail.capability(EntityProgressCapability.self)?.readingPosition,
                    format: BookReadingReportFormat(kind: detail.kind, alignment: bookAlignmentState.alignment)
                )
            else { return }

            do {
                try await reader.updateReadingProgress(id: detail.id, request: request)
            } catch is CancellationError {
                return
            } catch {
                return
            }

            await loadDetail()
            guard !Task.isCancelled,
                case .content(let refreshedDetail) = state.phase,
                refreshedDetail.id == detail.id
            else { return }
            await loadReadingState(for: refreshedDetail)
            if bookAlignmentState.usesLegacyAlignment {
                refreshBookChapterRows(for: refreshedDetail)
            } else {
                await loadBookAlignment(for: refreshedDetail)
            }
            dependencies.onEntityMutated()
        }
    #endif
}
