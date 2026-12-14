import Foundation
import Observation

/// Goes through the photos of a list one at a time.
@Observable
@MainActor
final class PhotoReviewSession {
    private static let pageSize = 40
    /// More photos load once this few are left to look at.
    private static let loadAhead = 12

    let list: PhotoReviewList
    let history = PhotoReviewHistory()
    let facts: PhotoReviewFacts
    var draft = PhotoReviewDraft()
    private(set) var entries: [PhotoReviewEntry] = []
    private(set) var index = 0
    private(set) var isLoaded = false
    /// Why the list, or its next photos, could not be loaded.
    private(set) var loadError: String?
    /// Photos of the list that are not loaded yet.
    private var waiting = 0
    private var isLoading = false
    private let service: any PhotosServicing
    private let trash: PhotoTrash

    init(list: PhotoReviewList, photos: PhotosDependencies) {
        self.list = list
        service = photos.service
        trash = PhotoTrash.of(photos.userID)
        facts = PhotoReviewFacts(photos: photos)
    }

    var photo: EntityThumbnail? { entries.indices.contains(index) ? entries[index].photo : nil }
    /// The photo on screen and the ones after it.
    var next: [EntityThumbnail] { entries.dropFirst(index).prefix(3).map(\.photo) }
    /// Photos nobody has decided on yet.
    var left: Int { entries.count { $0.decision == nil } + waiting }
    var total: Int { entries.count + waiting }
    var isFinished: Bool { isLoaded && left == 0 && photo == nil }

    func count(_ decision: PhotoReviewEntry.Decision) -> Int { entries.count { $0.decision == decision } }

    func load() async {
        guard !isLoaded else { return }
        await loadMore()
    }

    /// Goes through the list from its start, with the photos that are still on it.
    func restart() async {
        entries = []
        index = 0
        waiting = 0
        isLoaded = false
        await loadMore()
    }

    /// Replaces details of a photo after they were saved.
    func update(_ id: UUID, _ change: (inout EntityThumbnail) -> Void) {
        if let index = entries.firstIndex(where: { $0.photo.id == id }) { change(&entries[index].photo) }
    }

    /// Shows another photo of the list, which may be one that was decided on before.
    func goTo(_ index: Int) {
        guard entries.indices.contains(index), index != self.index else { return }
        draft.clear()
        self.index = index
    }

    // MARK: - Deciding

    func keep() async {
        await decide(.kept) { [service] photo in
            try await service.setKept(true, photoIDs: [photo.id])
        } revert: { [service] photo in
            try await service.setKept(false, photoIDs: [photo.id])
            if !photo.isOrganized { try await service.markNew([photo.id]) }
        }
    }

    /// Gives the photo a date, which is all that photos without one need.
    func keep(takenAt: LocalDateTime) async {
        await decide(.kept) { [service] photo in
            try await service.setDate(of: [photo.id], to: takenAt)
        } revert: { [service] photo in
            try await service.setDate(of: [photo.id], to: nil)
        }
    }

    /// Gives the photo a place, which is all that photos without one need.
    func keep(place: PhotoPlace) async {
        await decide(.kept) { [service] photo in
            try await service.setPlace(of: [photo.id], to: place, onlyMissing: false)
        } revert: { [service] photo in
            try await service.setPlace(of: [photo.id], to: nil, onlyMissing: false)
        }
    }

    func skip() async {
        await decide(.skipped) { _ in
        } revert: { _ in
        }
    }

    func moveToTrash() async {
        await decide(.trashed) { [trash] photo in
            trash.add([photo.id])
        } revert: { [trash] photo in
            trash.remove([photo.id])
        }
    }

    /// Keeps every photo that is new, apart from those in the trash. This cannot be taken back.
    func keepAll() async {
        guard await history.attempt({ try await service.organizeNewPhotos(excluding: trash.photoIDs) }) else { return }
        await restart()
    }

    private func decide(
        _ decision: PhotoReviewEntry.Decision, apply: @MainActor (EntityThumbnail) async throws -> Void,
        revert: @escaping @MainActor (EntityThumbnail) async throws -> Void
    ) async {
        guard entries.indices.contains(index) else { return }
        let (entry, start) = (entries[index], index)
        // Changing one's mind about an earlier photo starts from where it was before.
        if entry.decision == .trashed { trash.remove([entry.photo.id]) }
        // The next photo is there at once. A failure brings this one back.
        entries[index].decision = decision
        advance()
        guard await history.attempt({ try await apply(entry.photo) }) else {
            mark(entry.photo.id, entry.decision)
            index = start
            return
        }
        history.remember { [weak self] in
            try await revert(entry.photo)
            guard let self else { return }
            if entry.decision == .trashed { trash.add([entry.photo.id]) }
            bringBack(entry)
        }
    }

    /// Shows a photo again as it was, even after the list started over without it.
    private func bringBack(_ entry: PhotoReviewEntry) {
        if let index = entries.firstIndex(where: { $0.photo.id == entry.photo.id }) {
            entries[index].decision = entry.decision
            self.index = index
        } else {
            entries.insert(entry, at: index)
        }
    }

    private func mark(_ id: UUID, _ decision: PhotoReviewEntry.Decision?) {
        if let index = entries.firstIndex(where: { $0.photo.id == id }) { entries[index].decision = decision }
    }

    /// Moves to the next open photo, then to one passed over earlier, then past the end.
    private func advance() {
        let next = entries.indices.dropFirst(index + 1).first { entries[$0].decision == nil }
        let earlier = waiting > 0 ? nil : entries.firstIndex { $0.decision == nil }
        index = next ?? earlier ?? entries.count
        if waiting > 0, left - waiting < Self.loadAhead { Task { await loadMore() } }
    }

    /// Loads the list, or its next photos, if any are waiting.
    func loadMore() async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let known = entries.map(\.photo.id)
            let page = try await service.photosToReview(
                list, excluding: Array(Set(trash.photoIDs).union(known)), limit: Self.pageSize)
            entries += page.items.filter { !known.contains($0.id) }.map { PhotoReviewEntry(photo: $0) }
            waiting = max(0, page.totalCount - page.items.count)
            isLoaded = true
            loadError = nil
        } catch {
            if !Task.isCancelled { loadError = error.localizedDescription }
        }
    }
}
