import Foundation
import Observation

/// Deletes photos one after another.
@Observable
@MainActor
final class PhotoDeletion {
    private(set) var total = 0
    private(set) var finished = 0
    /// Photos that could not be deleted.
    private(set) var failed: [EntityThumbnail] = []
    private(set) var errorMessage: String?
    private var work: Task<Void, Never>?

    var isRunning: Bool { work != nil }

    /// Deletes photos until all were tried or ``stop()`` is called.
    /// - Returns: The photos that are gone.
    @discardableResult
    func delete(_ photos: [EntityThumbnail], with service: any PhotoEditing) async -> [EntityThumbnail] {
        guard work == nil else { return [] }
        total = photos.count
        finished = 0
        failed = []
        errorMessage = nil
        var deleted: [EntityThumbnail] = []
        let work = Task {
            for photo in photos {
                if Task.isCancelled { break }
                do {
                    try await service.deletePhoto(photo.id)
                    deleted.append(photo)
                } catch {
                    if Task.isCancelled { break }
                    failed.append(photo)
                    errorMessage = error.localizedDescription
                }
                finished += 1
            }
        }
        self.work = work
        await work.value
        self.work = nil
        return deleted
    }

    /// Keeps the photos that have not been deleted yet.
    func stop() { work?.cancel() }
}
