import Foundation

/// Focused reading use case for Entity Detail. It owns no presentation state;
/// the page's `EntityDetailReadingState` accepts only current outcomes.
@MainActor
struct EntityDetailReadingService {
    private let reader: (any BookReaderServicing)?

    init(reader: (any BookReaderServicing)?) {
        self.reader = reader
    }

    var isAvailable: Bool {
        reader != nil
    }

    func load(detail: EntityDetail) async -> EntityDetailReadingLoadOutcome {
        guard EntityReadingPolicy.supportsReading(detail), let reader else { return .unavailable }

        return await resolve(detail: detail, reader: reader)
    }

    func reload(detailID: UUID) async -> EntityDetailReadingLoadOutcome {
        guard let reader else { return .unavailable }

        do {
            let detail = try await reader.loadEntity(id: detailID)
            guard !Task.isCancelled else { return .cancelled }
            return await resolve(detail: detail, reader: reader)
        } catch is CancellationError {
            return .cancelled
        } catch {
            guard !Task.isCancelled else { return .cancelled }
            return .failure(error.localizedDescription)
        }
    }

    func startOver(
        detail: EntityDetail,
        readerMode: ReaderMode
    ) async -> EntityDetailReadingMutationOutcome {
        guard EntityReadingPolicy.supportsReading(detail), let reader else { return .unavailable }

        do {
            if EntityReadingPolicy.isSingleFileDocument(detail) {
                let refreshedDetail = try await reader.loadEntity(id: detail.id)
                guard let progress = progress(in: refreshedDetail), progress.total > 0 else {
                    return .failure("Reading progress is unavailable.")
                }
                try await reader.updateReadingProgress(
                    id: detail.id,
                    request: EntityProgressUpdateRequest(
                        currentEntityID: detail.id,
                        unit: progress.unit,
                        index: 0,
                        total: progress.total,
                        mode: progress.mode ?? readerMode,
                        completed: nil,
                        reset: true,
                        location: nil,
                        modality: readingModality(of: detail)
                    )
                )
                return await refreshedContent(detailID: detail.id)
            }

            let first: EntityDetail
            if detail.kind == .comicSeries || detail.kind == .comicVolume {
                guard let target = try await ComicReadingTarget.resolve(in: detail, reader: reader, fromBeginning: true)
                else { return .unavailable }
                first = target.chapter
            } else {
                first = detail
            }
            let start = try await BookReaderManifestResolver(loader: reader).resolve(
                selected: first,
                command: .read
            )
            guard let position = start.position(at: 0) else {
                return .failure(BookReaderManifestError.noReadablePages.localizedDescription)
            }
            try await reader.updateReadingProgress(
                id: start.bookID,
                request: EntityProgressUpdateRequest(
                    currentEntityID: position.chapterID,
                    unit: .page,
                    index: 0,
                    total: position.pageCount,
                    mode: readerMode,
                    completed: nil,
                    reset: true
                )
            )
            return await refreshedContent(detailID: detail.id)
        } catch is CancellationError {
            return .cancelled
        } catch {
            guard !Task.isCancelled else { return .cancelled }
            return .failure(error.localizedDescription)
        }
    }

    func toggleCompletion(
        detail: EntityDetail,
        manifest: BookReaderManifest?,
        container: ComicReadingTarget? = nil,
        status: MediaProgressStatus
    ) async -> EntityDetailReadingMutationOutcome {
        guard let reader else { return .unavailable }
        let request: EntityProgressUpdateRequest
        if let container, let lastID = container.chapterIDs.last {
            let completing = status != .completed
            request = .init(
                currentEntityID: completing ? lastID : container.chapter.id,
                unit: .item,
                index: completing ? container.chapterIDs.count : 0,
                total: container.chapterIDs.count,
                mode: nil,
                completed: completing,
                reset: false
            )
        } else if let manifest, let chapter = manifest.chapters.first,
            chapter.detail.kind == .comicInstallment, manifest.progress?.currentEntityID == nil {
            request = .init(
                currentEntityID: chapter.id,
                unit: .page,
                index: chapter.pages.count,
                total: chapter.pages.count,
                mode: manifest.readerMode,
                completed: true,
                reset: false
            )
        } else if let progress = manifest?.progress, let chapterID = progress.currentEntityID {
            request = .init(
                currentEntityID: chapterID,
                unit: progress.unit,
                index: progress.index,
                total: progress.total,
                mode: progress.mode,
                completed: status != .completed,
                reset: false,
                location: progress.location,
                modality: readingModality(of: detail)
            )
        } else {
            return .failure("Reading progress is unavailable.")
        }

        do {
            try await reader.updateReadingProgress(id: detail.id, request: request)
            return await refreshedContent(detailID: detail.id)
        } catch is CancellationError {
            return .cancelled
        } catch {
            guard !Task.isCancelled else { return .cancelled }
            return .failure(error.localizedDescription)
        }
    }

    private func refreshedContent(detailID: UUID) async -> EntityDetailReadingMutationOutcome {
        switch await reload(detailID: detailID) {
        case .content(let manifest): return .content(manifest)
        case .comicContainer(let target): return .comicContainer(target)
        case .singleFile(let detail): return .singleFile(detail)
        case .failure(let message): return .failure(message)
        case .cancelled: return .cancelled
        case .unavailable: return .unavailable
        }
    }

    private func resolve(
        detail: EntityDetail,
        reader: any BookReaderServicing
    ) async -> EntityDetailReadingLoadOutcome {
        guard EntityReadingPolicy.supportsReading(detail) else { return .unavailable }

        do {
            if EntityReadingPolicy.isSingleFileDocument(detail) {
                guard !Task.isCancelled else { return .cancelled }
                return .singleFile(detail)
            }
            if detail.kind == .comicSeries || detail.kind == .comicVolume {
                guard let target = try await ComicReadingTarget.resolve(in: detail, reader: reader)
                else { return .unavailable }
                try Task.checkCancellation()
                return .comicContainer(target)
            }
            let manifest = try await BookReaderManifestResolver(loader: reader).resolve(
                selected: detail,
                command: .resume
            )
            guard !Task.isCancelled else { return .cancelled }
            return .content(manifest)
        } catch is CancellationError {
            return .cancelled
        } catch {
            guard !Task.isCancelled else { return .cancelled }
            return .failure(error.localizedDescription)
        }
    }

    /// The reading modality for kinds that keep a reading checkpoint, such as Books.
    private func readingModality(of detail: EntityDetail) -> ConsumptionModality? {
        BookReadingReportFormat(kind: detail.kind, alignment: nil).modality
    }

    private func progress(in detail: EntityDetail) -> EntityProgressCapability? {
        detail.capability(EntityProgressCapability.self)?.readingPosition
    }
}
