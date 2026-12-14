import Foundation
import Observation

/// Photos marked for deletion while reviewing. Nothing is deleted until the person confirms it for all of them
/// at once, so the marks stay on this device.
@Observable
@MainActor
final class PhotoTrash {
    private static var trashes: [UUID: PhotoTrash] = [:]

    private(set) var photoIDs: [UUID]
    @ObservationIgnored private let key: String
    @ObservationIgnored private let storage: UserDefaults

    /// The trash of an account, shared by every page.
    static func of(_ userID: UUID) -> PhotoTrash {
        if let trash = trashes[userID] { return trash }
        let trash = PhotoTrash(userID: userID)
        trashes[userID] = trash
        return trash
    }

    init(userID: UUID, storage: UserDefaults = .standard) {
        key = "photos.trash.\(userID.uuidString.lowercased())"
        self.storage = storage
        photoIDs = (storage.stringArray(forKey: key) ?? []).compactMap(UUID.init)
    }

    func add(_ added: some Sequence<UUID>) {
        let known = Set(photoIDs)
        save(photoIDs + added.filter { !known.contains($0) })
    }

    /// Takes photos out, because they are kept after all or their files are gone.
    func remove(_ removed: some Sequence<UUID>) {
        let removed = Set(removed)
        save(photoIDs.filter { !removed.contains($0) })
    }

    private func save(_ photoIDs: [UUID]) {
        self.photoIDs = photoIDs
        storage.set(photoIDs.map(\.uuidString), forKey: key)
    }
}
