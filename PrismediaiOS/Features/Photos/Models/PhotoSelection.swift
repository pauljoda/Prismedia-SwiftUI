import Foundation
import Observation

/// The photos picked on one page.
@Observable
@MainActor
final class PhotoSelection {
    private struct Pick {
        let photo: EntityThumbnail
        let day: LocalDay?
    }

    private(set) var isActive = false
    private var picks: [UUID: Pick] = [:]
    /// The order in which photos were picked.
    private var order: [UUID] = []
    /// The picks when a finger started to slide over the photos.
    @ObservationIgnored private var slideStart: (picks: [UUID: Pick], order: [UUID])?

    var count: Int { picks.count }
    var isEmpty: Bool { picks.isEmpty }
    var photoIDs: [UUID] { order }
    var photos: [EntityThumbnail] { order.compactMap { picks[$0]?.photo } }

    func begin() { isActive = true }

    func end() {
        isActive = false
        clear()
    }

    func clear() {
        picks = [:]
        order = []
    }

    func contains(_ photoID: UUID?) -> Bool {
        photoID.map { picks[$0] != nil } ?? false
    }

    func count(on day: PhotoDay) -> Int {
        picks.values.count { $0.day == day.date }
    }

    /// Whether every photo of a day is picked.
    func contains(_ day: PhotoDay) -> Bool {
        picks.count >= day.shapes.count && count(on: day) == day.shapes.count
    }

    func set(_ isSelected: Bool, _ photos: some Sequence<EntityThumbnail>, on day: LocalDay?) {
        isActive = true
        var removed: Set<UUID> = []
        for photo in photos {
            if isSelected {
                if picks.updateValue(Pick(photo: photo, day: day), forKey: photo.id) == nil { order.append(photo.id) }
            } else if picks.removeValue(forKey: photo.id) != nil {
                removed.insert(photo.id)
            }
        }
        if !removed.isEmpty { order.removeAll(where: removed.contains) }
    }

    /// Applies a saved change to every picked photo.
    func update(_ change: (inout EntityThumbnail) -> Void) {
        picks = picks.mapValues { pick in
            var photo = pick.photo
            change(&photo)
            return Pick(photo: photo, day: pick.day)
        }
    }

    // MARK: - Sliding

    func beginSlide() { slideStart = (picks, order) }

    /// Picks, or lets go of, the photos between the start of a slide and the finger. Photos it left again
    /// are as they were.
    func slide(_ isSelected: Bool, over photos: [(photo: EntityThumbnail, day: LocalDay?)]) {
        guard let slideStart else { return }
        (picks, order) = slideStart
        for (photo, day) in photos { set(isSelected, CollectionOfOne(photo), on: day) }
    }

    func endSlide() { slideStart = nil }
}
