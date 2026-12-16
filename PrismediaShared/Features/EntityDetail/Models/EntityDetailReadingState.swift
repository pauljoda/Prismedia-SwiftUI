import Foundation

/// Value state owned by `EntityDetailView` for its independent reading surface.
/// Request generations prevent an older entity or mutation response from
/// replacing the currently rendered reading state.
struct EntityDetailReadingState: Hashable, Sendable {
    private(set) var phase: EntityDetailReadingPhase = .idle
    private(set) var isMutating = false
    private(set) var errorMessage: String?

    private var entityID: UUID?
    private var generation = 0

    var comicContainer: ComicReadingTarget? {
        guard case .comicContainer(let target) = phase else { return nil }
        return target
    }

    var isComic: Bool {
        comicContainer != nil || manifest?.chapters.first?.detail.kind == .comicInstallment
    }

    var manifest: BookReaderManifest? {
        switch phase {
        case .content(let manifest):
            return manifest
        case .singleFile(let detail):
            return singleFileManifest(detail)
        case .comicContainer, .idle, .loading, .failure:
            return nil
        }
    }

    /// Only highlight a bookmark that belongs to the displayed installment.
    var bookmarkedPage: Int? {
        guard let chapter = manifest?.chapters.first,
            let progress = chapter.detail.capability(EntityProgressCapability.self),
            progress.currentEntityID == chapter.detail.id, progress.completedAt == nil,
            !chapter.pages.isEmpty
        else { return nil }
        return min(max(0, progress.index), chapter.pages.count - 1)
    }

    var progressPresentation: ReadingProgressPresentation? {
        switch phase {
        case .comicContainer(let target):
            return ReadingProgressPresentation(comic: target.chapter, container: target)
        case .content(let manifest):
            if let chapter = manifest.chapters.first, chapter.detail.kind == .comicInstallment {
                return ReadingProgressPresentation(comic: chapter.detail, manifestPageCount: chapter.pages.count)
            }
            return ReadingProgressPresentation(
                progress: manifest.progress?.readingPosition,
                chapters: manifest.chapters.map(\.summary)
            )
        case .singleFile(let detail):
            return ReadingProgressPresentation(
                singleFileProgress: detail.capability(EntityProgressCapability.self)?.readingPosition
            )
        case .idle, .loading, .failure:
            return nil
        }
    }

    @discardableResult
    mutating func beginLoad(entityID: UUID) -> EntityDetailReadingRequest {
        let request = nextRequest(entityID: entityID)
        self.entityID = entityID
        phase = .loading
        isMutating = false
        errorMessage = nil
        return request
    }

    mutating func finishLoad(
        _ outcome: EntityDetailReadingLoadOutcome,
        request: EntityDetailReadingRequest
    ) {
        guard isCurrent(request) else { return }

        switch outcome {
        case .comicContainer(let target):
            phase = .comicContainer(target)
        case .content(let manifest):
            phase = .content(manifest)
        case .singleFile(let detail):
            phase = .singleFile(detail)
        case .failure(let message):
            phase = .failure(message)
        case .cancelled, .unavailable:
            phase = .idle
        }
    }

    mutating func beginMutation() -> EntityDetailReadingRequest? {
        guard !isMutating, manifest != nil || comicContainer != nil, let entityID else { return nil }
        let request = nextRequest(entityID: entityID)
        isMutating = true
        errorMessage = nil
        return request
    }

    @discardableResult
    mutating func finishMutation(
        _ outcome: EntityDetailReadingMutationOutcome,
        request: EntityDetailReadingRequest
    ) -> Bool {
        guard isCurrent(request) else { return false }
        isMutating = false

        switch outcome {
        case .comicContainer(let target):
            phase = .comicContainer(target)
            return true
        case .content(let manifest):
            phase = .content(manifest)
            return true
        case .singleFile(let detail):
            phase = .singleFile(detail)
            return true
        case .failure(let message):
            errorMessage = message
            return false
        case .cancelled:
            return false
        case .unavailable:
            errorMessage = "Reading progress is unavailable."
            return false
        }
    }

    mutating func dismissError() {
        errorMessage = nil
    }

    mutating func reset() {
        generation += 1
        entityID = nil
        phase = .idle
        isMutating = false
        errorMessage = nil
    }

    func primaryActions(
        fallback: [EntityDetailAction],
        entityKind: EntityKind
    ) -> [EntityDetailAction] {
        guard let status = progressPresentation?.status else { return fallback }
        let completed = status == .completed

        let suffix: String
        switch entityKind {
        case .bookVolume: suffix = " Volume"
        case .bookChapter: suffix = " Chapter"
        default: suffix = ""
        }

        if status != .inProgress {
            return [
                EntityDetailAction(
                    id: .read,
                    title: completed ? "Re-read\(suffix)" : "Read\(suffix)",
                    systemImage: "book.fill",
                    isSelected: false,
                    isPrimary: true
                )
            ]
        }

        return [
            EntityDetailAction(
                id: .resume,
                title: "Resume\(suffix)",
                systemImage: "book.pages",
                isSelected: false,
                isPrimary: true
            )
        ]
    }

    var requiresResetBeforeReading: Bool {
        progressPresentation?.status == .completed
    }

    private mutating func nextRequest(entityID: UUID) -> EntityDetailReadingRequest {
        generation += 1
        return EntityDetailReadingRequest(entityID: entityID, generation: generation)
    }

    private func isCurrent(_ request: EntityDetailReadingRequest) -> Bool {
        request.entityID == entityID && request.generation == generation
    }

    private func singleFileManifest(_ detail: EntityDetail) -> BookReaderManifest {
        let defaultMode: ReaderMode = detail.bookFormat == .pdf ? .scrolled : .paged
        let progress: EntityProgressCapability? = detail.capability(EntityProgressCapability.self)?.readingPosition
        return BookReaderManifest(
            bookID: detail.id,
            title: detail.title,
            chapters: [],
            nextChapter: nil,
            progress: progress,
            initialIndex: 0,
            readerMode: progress?.mode ?? defaultMode
        )
    }
}
