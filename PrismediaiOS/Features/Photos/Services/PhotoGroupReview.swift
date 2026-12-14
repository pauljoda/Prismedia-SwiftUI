import Foundation
import Observation

/// Compares the groups of a list. Choosing only marks photos; settling a group carries the choice out.
@Observable
@MainActor
final class PhotoGroupReview {
    private static let pageSize = 20

    let list: PhotoReviewList
    let history = PhotoReviewHistory()
    private(set) var groups: [PhotoReviewGroup] = []
    /// Groups on the list, including those that are not loaded yet.
    private(set) var total = 0
    private(set) var isLoaded = false
    /// Why the groups could not be loaded.
    private(set) var loadError: String?
    private let service: any PhotosServicing
    private let trash: PhotoTrash

    init(list: PhotoReviewList, service: any PhotosServicing, trash: PhotoTrash) {
        self.list = list
        self.service = service
        self.trash = trash
    }

    /// Groups with photos that will go to the trash.
    var decided: [PhotoReviewGroup] { groups.filter { !$0.rejected.isEmpty } }
    var rejectedCount: Int { groups.reduce(0) { $0 + $1.rejected.count } }
    var freedBytes: Int64 { groups.reduce(0) { $0 + $1.freedBytes } }

    func load() async {
        do {
            let page = try await service.groupsToReview(list, excluding: trash.photoIDs, limit: Self.pageSize)
            let shown = Dictionary(uniqueKeysWithValues: groups.map { ($0.id, $0) })
            groups = page.groups.filter { $0.photos.count > 1 }.map { group in
                let group = PhotoReviewGroup(members: group.photos)
                return shown[group.id] ?? group
            }
            total = page.totalCount
            isLoaded = true
            loadError = nil
        } catch {
            if !Task.isCancelled { loadError = error.localizedDescription }
        }
    }

    func toggle(_ photoID: UUID, in group: PhotoReviewGroup) {
        change(group) { $0.rejected.formSymmetricDifference([photoID]) }
    }

    func keepBest(in group: PhotoReviewGroup) {
        change(group) { $0.keepBest() }
    }

    func keepBestInAll() {
        for index in groups.indices { groups[index].keepBest() }
    }

    func keepAll(of group: PhotoReviewGroup) async {
        await settle([PhotoReviewGroup(members: group.members)])
    }

    /// Moves the rejected photos of the groups to the trash and records that the others were compared.
    func settle(_ settled: [PhotoReviewGroup]) async {
        let rejected = settled.flatMap(\.rejected)
        let kept = settled.flatMap { group in
            group.members.map(\.photo).filter { !group.rejected.contains($0.id) }
        }
        let keptIDs = kept.map(\.id)
        let isSaved = await history.attempt {
            if !keptIDs.isEmpty {
                try await service.setCompared(true, photoIDs: keptIDs)
                try await service.setKept(true, photoIDs: keptIDs)
            }
            trash.add(rejected)
        }
        guard isSaved else { return }
        let ids = Set(settled.map(\.id))
        groups.removeAll { ids.contains($0.id) }
        total = max(0, total - ids.count)
        history.remember { [weak self, service, trash] in
            if !keptIDs.isEmpty {
                try await service.setCompared(false, photoIDs: keptIDs)
                try await service.setKept(false, photoIDs: keptIDs)
                let new = kept.filter { !$0.isOrganized }.map(\.id)
                if !new.isEmpty { try await service.markNew(new) }
            }
            trash.remove(rejected)
            self?.groups.insert(contentsOf: settled, at: 0)
            self?.total += ids.count
        }
        if groups.isEmpty, total > 0 { await load() }
    }

    private func change(_ group: PhotoReviewGroup, _ change: (inout PhotoReviewGroup) -> Void) {
        if let index = groups.firstIndex(where: { $0.id == group.id }) { change(&groups[index]) }
    }
}
