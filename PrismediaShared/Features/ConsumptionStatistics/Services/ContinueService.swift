import Foundation

/// Hiding a title never changes its progress. Completion retains the current locator or exact listening position.
@MainActor
struct ContinueService {
    let loader: any PersonalActivityLoading
    let dependencies: EntityDetailDependencies

    func canComplete(_ item: EntityThumbnail) -> Bool {
        switch item.kind {
        case .movie, .video, .videoEpisode, .audioTrack: true
        case .book, .bookChapter, .comicInstallment, .comicVolume, .comicSeries, .videoSeason, .videoSeries:
            dependencies.progressMutator != nil
        default: false
        }
    }

    func complete(_ item: EntityThumbnail) async throws {
        switch item.kind {
        case .movie, .video, .videoEpisode, .audioTrack:
            try await loader.completePlayback(id: item.id)
        default:
            let detail = try await dependencies.detailLoader.loadEntity(id: item.id)
            guard let progress = detail.capability(EntityProgressCapability.self),
                  let mutator = dependencies.progressMutator else { throw PrismediaAPIError.invalidResponse }
            if progress.completedAt != nil { return }
            let request: EntityProgressUpdateRequest
            if item.kind == .book, progress.lastModality == .listening,
               let position = progress.checkpoint(for: .listening) {
                request = .listening(
                    BookListeningPositionRequest(
                        trackEntityID: position.positionEntityID, markerID: position.markerID,
                        offsetSeconds: max(0, position.offsetSeconds ?? Double(position.index))
                    ),
                    completed: true
                )
            } else {
                guard let current = progress.currentEntityID, progress.total > 0 else {
                    throw PrismediaAPIError.invalidResponse
                }
                request = EntityProgressUpdateRequest(
                    currentEntityID: current, unit: progress.unit, index: progress.index, total: progress.total,
                    mode: progress.mode, completed: true, location: progress.location,
                    modality: item.kind == .book ? .reading : nil
                )
            }
            _ = try await mutator.updateProgress(id: item.id, request: request)
        }
    }
}
