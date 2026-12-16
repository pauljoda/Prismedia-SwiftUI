#if os(iOS) || os(macOS)
    import Foundation

    extension EntityDetailView {
        // MARK: - Actions - Chapter Rows

        /// Rebuilds the chapter rows: the server's alignment rows when it serves them, the rows
        /// built from an older server's chapter map, and none while the progress contract is
        /// undecided or the server alignment has not loaded.
        func refreshBookChapterRows(for detail: EntityDetail) {
            switch bookAlignmentState.contract {
            case .legacyCursor:
                refreshLegacyBookChapterRows(for: detail)
                return
            case .serverAlignment, nil:
                break
            }
            guard let alignment = bookAlignmentState.alignment else {
                mappedBookChapters = []
                return
            }
            let tracksByID = Dictionary(
                (audiobookProjection?.tracks ?? []).map { ($0.id, $0) },
                uniquingKeysWith: { first, _ in first }
            )
            let currentRowID = alignment.resume?.continueTarget?.rowID
            let reading = alignment.resume?.readingResume(isLinked: alignment.isLinked)
            let listening = alignment.resume?.listeningResume(isLinked: alignment.isLinked)
            var chapters = alignment.rows.map { row in
                BookChapterMapping(
                    row: row, tracksByID: tracksByID, isCurrentProgress: row.id == currentRowID,
                    reading: reading, listening: listening
                )
            }
            // Unmarked audiobook parts remain directly playable even without an alignment row.
            let mapped = Set(chapters.compactMap { $0.audioTrack?.id })
            for part in audiobookProjection?.tracks ?? [] where !mapped.contains(part.id) {
                chapters.append(
                    BookChapterMapping(part: part, order: chapters.count, resume: listening?.listening?.resumePoint)
                )
            }
            mappedBookChapters = chapters
        }

        func bookChapterProgressLabel(for detail: EntityDetail) -> String? {
            if bookAlignmentState.alignment?.resume?.lastModality == .listening {
                return audiobookPresentation(for: detail)?.progress.positionLabel
            }
            if let progress = readingState.progressPresentation {
                if let positionLabel = progress.positionLabel { return positionLabel }
                if progress.status == .completed { return "Complete" }
                return "\(progress.percent)% read"
            }
            return audiobookPresentation(for: detail)?.progress.positionLabel
        }

        // MARK: - Actions - Progress Card

        func combinedProgressPresentation(
            for detail: EntityDetail
        ) -> BookCombinedProgressPresentation? {
            guard hasCombinedProgressCard(for: detail) else { return nil }
            let progress: EntityProgressCapability? = detail.capability()
            guard let alignment = bookAlignmentState.alignment else {
                if bookAlignmentState.usesLegacyAlignment {
                    return legacyCombinedProgressPresentation(for: detail)
                }
                // While the alignment loads, the Book's own progress already says whether reading and
                // listening are kept separate, so the card takes its final shape with its actions busy.
                return BookCombinedProgressPresentation(
                    progress: progress,
                    reading: readingState.progressPresentation,
                    activitySeconds: detail.capability(EntityConsumptionCapability.self)?.activeSeconds,
                    isLoading: true,
                    isBusy: true,
                    actions: BookCombinedProgressActions(
                        resume: nil,
                        isCompleted: progress?.completedAt != nil,
                        isLinked: progress?.separate == nil
                    ),
                    separate: progress?.separate
                )
            }
            // The consumed high-water mark may be ahead of a bookmark moved backwards.
            let positionPercent: Int?
            if alignment.resume?.lastModality == .listening {
                positionPercent = audiobookPresentation(for: detail)?.progress.percent
            } else if let target = alignment.resume?.exactReading, target.positionEntityID == detail.id,
                target.total > 0, target.pageIndex == nil
            {
                positionPercent = Int((100 * Double(min(target.total, max(0, target.index))) / Double(target.total)).rounded())
            } else {
                positionPercent = nil
            }
            return BookCombinedProgressPresentation(
                progress: progress,
                reading: readingState.progressPresentation,
                chapterLabel: mappedBookChapters.first(where: \.isCurrentProgress)?.title,
                positionPercent: positionPercent,
                activitySeconds: detail.capability(EntityConsumptionCapability.self)?.activeSeconds,
                isLoading: bookProgressLoadingState.isLoading,
                isBusy: readingState.isMutating || isListeningMutating || isAudiobookLoading
                    || bookProgressLoadingState.isLoading,
                actions: BookCombinedProgressActions(
                    resume: alignment.resume,
                    isCompleted: progress?.completedAt != nil,
                    isLinked: alignment.isLinked
                ),
                separate: alignment.separateProgress
            )
        }

        /// Whether the Book offers reading and listening together. The server decides from the
        /// modalities the Book has content for; older servers fall back to the local check. Until
        /// the alignment loads, a Book with a readable rendition beside its audio keeps the card's
        /// place instead of first drawing reading and listening as separate sections.
        func hasCombinedProgressCard(for detail: EntityDetail) -> Bool {
            guard AudiobookPlaybackProjection(detail: detail) != nil else { return false }
            if let alignment = bookAlignmentState.alignment {
                return alignment.supportsReadingAndListening
            }
            if bookAlignmentState.usesLegacyAlignment {
                return legacyHasCombinedProgressCard(for: detail)
            }
            return detail.kind == .book && detail.bookFormat != .audio
        }

        // MARK: - Actions - Resume Targets

        /// Where "Continue Reading" opens: the server's continue target. An exact reading position resumes
        /// against the device's own checkpoint; a position carried over from newer listening opens as
        /// given, so an older reading position on this device cannot win. Nil resumes the reader from its
        /// own position, including while the progress contract is undecided.
        func readingResumeOpening(
            for detail: EntityDetail
        ) -> (destination: BookReadingDestination, command: BookReaderCommand)? {
            if bookAlignmentState.usesLegacyAlignment {
                return legacyReadingResumeDestination(for: detail).map { ($0, .resume) }
            }
            guard let alignment = bookAlignmentState.alignment,
                let target = alignment.resume?.readingResume(isLinked: alignment.isLinked),
                let reading = target.reading
            else { return nil }
            let command: BookReaderCommand = target.basis == .exact ? .resume : .read
            return reading.destination(inWork: detail.id).map { ($0, command) }
        }

        /// The reading position aligned from the audiobook that is playing, fetched from the server
        /// after the latest listening position has been reported.
        func currentAudiobookReadingTarget(
            for detail: EntityDetail
        ) async -> BookReaderLocationTarget? {
            guard musicPlayer.currentTrack != nil else { return nil }
            if bookAlignmentState.usesLegacyAlignment {
                return legacyCurrentAudiobookReadingTarget()
            }
            guard musicPlayer.context?.playbackOwnerEntityID == detail.id,
                bookAlignmentState.alignment?.isLinked != false
            else { return nil }
            musicPlayer.persistProgressHeartbeat()
            await musicPlayer.flushPendingPlaybackReports()
            guard await loadBookAlignment(for: detail) else { return nil }
            guard let reading = bookAlignmentState.alignment?.resume?.switchToReading.aligned?.reading,
                let chapterLocation = reading.chapterLocation
            else { return nil }
            return BookReaderLocationTarget(location: chapterLocation, progression: reading.chapterFraction ?? 0)
        }

        // MARK: - Actions - Opening

        func openBookChapter(_ chapter: BookChapterMapping, combined: Bool) {
            guard case .content(let detail) = state.phase,
                let readTarget = chapter.readTarget
            else { return }

            if combined {
                switch bookAlignmentState.contract {
                case .serverAlignment:
                    openCombinedChapter(chapter, detail: detail)
                case .legacyCursor:
                    openLegacyCombinedChapter(chapter, detail: detail)
                case nil:
                    break
                }
                return
            }

            pauseCompanionAudiobook(of: detail)
            if let resume = chapter.readingResume,
                let destination = resume.reading?.destination(inWork: detail.id)
            {
                presentBookReader(
                    detail: detail, destination: destination,
                    command: resume.basis == .exact ? .resume : .read
                )
                return
            }

            switch readTarget {
            case .epub(let location):
                presentReader(
                    detail: detail,
                    location: location,
                    companionAudiobookBookID: nil,
                    companionAudiobookTrackID: nil
                )
            case .entityChapter(let chapterID):
                Task { await presentEntityChapterReader(chapterID: chapterID, command: .read) }
            }
        }

        /// Starts both sides of a chosen chapter of a Linked Book: the server's combined position
        /// when it sits in that chapter, otherwise the start of the chapter on both sides. A Separate
        /// Book never starts both together.
        private func openCombinedChapter(_ chapter: BookChapterMapping, detail: EntityDetail) {
            guard bookAlignmentState.alignment?.isLinked != false else { return }
            if let combined = bookAlignmentState.alignment?.resume?.combined.aligned,
                combined.rowID == chapter.id,
                combined.reading != nil,
                combined.listening != nil
            {
                Task { await openCombinedReader(for: detail) }
                return
            }
            guard let track = chapter.audioTrack, let readTarget = chapter.readTarget else { return }
            pauseCompanionAudiobook(of: detail)
            presentBookReader(
                detail: detail,
                destination: readTarget.chapterStart,
                command: .read,
                companion: AudiobookResumePoint(
                    trackID: track.id,
                    trackOffsetSeconds: chapter.audioStartSeconds ?? 0
                )
            )
        }

        func openCombinedReader(for detail: EntityDetail) async {
            let progressLoad = bookProgressLoadingState.begin()
            defer { bookProgressLoadingState.finish(progressLoad) }
            if musicPlayer.context?.playbackOwnerEntityID == detail.id,
                musicPlayer.context?.playbackOwnerEntityKind == .book
            {
                if musicPlayer.isPlaying { musicPlayer.pause() }
                await musicPlayer.flushPendingPlaybackReports()
            }
            guard await refreshBookResumeTargets(for: detail),
                case .content(let refreshedDetail) = state.phase,
                refreshedDetail.id == detail.id
            else { return }
            if bookAlignmentState.usesLegacyAlignment {
                openLegacyCombinedReader(for: refreshedDetail)
                return
            }

            guard bookAlignmentState.usesServerAlignment,
                bookAlignmentState.alignment?.isLinked != false,
                let combined = bookAlignmentState.alignment?.resume?.combined.aligned,
                let reading = combined.reading,
                let listening = combined.listening
            else { return }
            presentBookReader(
                detail: refreshedDetail,
                destination: reading.destination(inWork: refreshedDetail.id),
                command: .read,
                companion: listening.resumePoint
            )
        }

        /// Opens the reader at `destination`, optionally starting the audiobook alongside. A nil
        /// destination resumes the reader from its own saved position.
        func presentBookReader(
            detail: EntityDetail,
            destination: BookReadingDestination?,
            command: BookReaderCommand,
            companion: AudiobookResumePoint? = nil
        ) {
            guard dependencies.readerService != nil else { return }
            let readingUpdatedAt = detail.capability(EntityProgressCapability.self)?.readingPosition.updatedAt
            let companionBookID = companion == nil ? nil : detail.id
            switch destination {
            case .epubLocator(let location):
                readerPresentation = .init(
                    detail: detail,
                    command: command,
                    initialEPUBLocation: location,
                    initialEPUBUpdatedAt: readingUpdatedAt,
                    companionAudiobookBookID: companionBookID,
                    companionAudiobookTrackID: companion?.trackID,
                    companionAudiobookStartSeconds: companion?.trackOffsetSeconds ?? 0
                )
            case .epubChapter(let target):
                readerPresentation = .init(
                    detail: detail,
                    command: command,
                    initialEPUBLocation: target.location,
                    initialEPUBProgression: target.progression,
                    initialEPUBUpdatedAt: readingUpdatedAt,
                    companionAudiobookBookID: companionBookID,
                    companionAudiobookTrackID: companion?.trackID,
                    companionAudiobookStartSeconds: companion?.trackOffsetSeconds ?? 0
                )
            case .chapterPage(let chapterID, let pageIndex):
                Task {
                    guard let chapter = try? await dependencies.detailLoader.loadEntity(id: chapterID) else {
                        return
                    }
                    readerPresentation = .init(
                        detail: chapter,
                        command: .page(pageIndex),
                        companionAudiobookBookID: companionBookID,
                        companionAudiobookTrackID: companion?.trackID,
                        companionAudiobookStartSeconds: companion?.trackOffsetSeconds ?? 0
                    )
                }
            case nil:
                readerPresentation = .init(
                    detail: detail,
                    command: .resume,
                    initialEPUBUpdatedAt: readingUpdatedAt,
                    companionAudiobookBookID: companionBookID,
                    companionAudiobookTrackID: companion?.trackID,
                    companionAudiobookStartSeconds: companion?.trackOffsetSeconds ?? 0
                )
            }
        }

        func presentEntityChapterReader(
            chapterID: UUID,
            command: BookReaderCommand
        ) async {
            guard let chapter = try? await dependencies.detailLoader.loadEntity(id: chapterID) else {
                return
            }
            presentReader(detail: chapter, command: command)
        }

        /// Pauses this Book's audiobook before opening the reader so both formats cannot send
        /// competing progress. Read & Listen restarts its companion at the chosen reading position.
        func pauseCompanionAudiobook(of detail: EntityDetail) {
            let isCurrentBook =
                musicPlayer.context?.playbackOwnerEntityID == detail.id
                && musicPlayer.context?.playbackOwnerEntityKind == .book
            if isCurrentBook, musicPlayer.isPlaying { musicPlayer.pause() }
        }

        func beginCombinedPlayback(for presentation: EntityReaderPresentation) {
            pendingCombinedPlaybackTask?.cancel()
            pendingCombinedPlaybackTask = Task { @MainActor in
                do {
                    try await Task.sleep(for: .seconds(1))
                } catch {
                    return
                }
                guard !Task.isCancelled,
                    readerPresentation == presentation,
                    let bookID = presentation.companionAudiobookBookID,
                    let trackID = presentation.companionAudiobookTrackID,
                    let projection = audiobookProjection,
                    projection.bookID == bookID,
                    projection.tracks.contains(where: { $0.id == trackID })
                else { return }

                play(
                    projection,
                    startingAt: trackID,
                    startSeconds: presentation.companionAudiobookStartSeconds
                )
                refreshBookChapterRows(for: presentation.detail)
                pendingCombinedPlaybackTask = nil
            }
        }
    }
#endif
