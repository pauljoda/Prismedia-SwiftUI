import Foundation

/// A series or volume owns aggregate progress, but the reader must open and save pages on a chapter.
struct ComicReadingTarget: Hashable, Sendable {
    let chapter: EntityDetail
    let chapterIDs: [UUID]
    let volumeTitle: String?
    let progress: EntityProgressCapability?

    /// Loads a single readable chapter after validating the saved pointer against this container.
    static func resolve(
        in detail: EntityDetail,
        reader: any EntityPageReaderServicing,
        fromBeginning: Bool = false
    ) async throws -> Self? {
        let (items, volumes) = try await sequence(in: detail, reader: reader)
        let progress = detail.capability(EntityProgressCapability.self)
        let current = items.first { $0.id == progress?.currentEntityID }
        let preferred: EntityThumbnail? = fromBeginning || progress?.completedAt != nil
            ? nil
            : current ?? items.first(where: \.isInProgress) ?? items.first(where: { !$0.isFinished })
        var candidates = items
        if let preferred {
            candidates.removeAll { $0.id == preferred.id }
            candidates.insert(preferred, at: 0)
        }
        for item in candidates {
            try Task.checkCancellation()
            let chapter = try await reader.loadEntity(id: item.id)
            guard chapter.kind == .comicInstallment, chapter.hasSourceMedia,
                EntityReadingPolicy.supportsReading(chapter)
            else { continue }
            let volume = volumes.first { $0.id == chapter.parentEntityID }
            return Self(
                chapter: chapter,
                chapterIDs: items.map(\.id),
                volumeTitle: volume?.title,
                progress: current?.id == chapter.id || progress?.completedAt != nil ? progress : nil
            )
        }
        return nil
    }

    /// The same order drives opening and Next Chapter, including the transition between volumes.
    static func installments(
        in detail: EntityDetail, reader: any EntityPageReaderServicing
    ) async throws -> [EntityThumbnail] {
        try await sequence(in: detail, reader: reader).chapters
    }

    /// Keep volume names from the complete batch. A saved chapter can be outside the detail preview.
    private static func sequence(
        in detail: EntityDetail, reader: any EntityPageReaderServicing
    ) async throws -> (chapters: [EntityThumbnail], volumes: [EntityThumbnail]) {
        let children = try await reader.loadReaderChildren(parentIDs: [detail.id])
            .first { $0.parentId == detail.id }?.items ?? []
        let volumes = children.filter { $0.kind == .comicVolume }
            .sorted(by: BookReaderManifestResolver.sequenceOrder)
        let nested = try await reader.loadReaderChildren(parentIDs: volumes.map(\.id))
        let groups = Dictionary(grouping: nested, by: \.parentId)
        let scopes = [children] + volumes.map { groups[$0.id]?.flatMap(\.items) ?? [] }
        let chapters = scopes.flatMap { items in
            items.filter { $0.kind == .comicInstallment && $0.hasSourceMedia && !$0.isWanted }
                .sorted(by: BookReaderManifestResolver.sequenceOrder)
        }
        return (chapters, volumes)
    }
}
