import Foundation

/// Copies or repeated shots to choose between. The one most worth keeping comes first.
struct PhotoReviewGroup: Hashable, Identifiable, Sendable {
    let members: [PhotoGroupMember]
    /// Photos that will go to the trash.
    var rejected: Set<UUID> = []

    var id: Set<UUID> { Set(members.map(\.id)) }

    /// Size of the files that will go to the trash.
    var freedBytes: Int64 {
        members.filter { rejected.contains($0.id) }.reduce(0) { $0 + ($1.sizeBytes ?? 0) }
    }

    mutating func keepBest() {
        rejected = Set(members.dropFirst().map(\.id))
    }
}
