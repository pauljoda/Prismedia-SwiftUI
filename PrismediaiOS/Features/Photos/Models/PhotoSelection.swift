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

    /// Whether every photo of a day is picked.
    func contains(_ day: PhotoDay) -> Bool {
        picks.count >= day.shapes.count && picks.values.count { $0.day == day.date } == day.shapes.count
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
}
