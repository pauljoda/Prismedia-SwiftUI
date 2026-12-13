import Foundation

/// One photo of a group, with what helps to choose between them.
struct PhotoGroupMember: Decodable, Hashable, Identifiable, Sendable {
    let photo: EntityThumbnail
    let takenAt: LocalDateTime?
    let width: Int?
    let height: Int?
    let sizeBytes: Int64?
    let folder: String?
    /// Crispness from 0 to 100; nil when there is too little detail to judge.
    let sharpness: Int?
    let hasPlace: Bool
    let tagCount: Int

    var id: UUID { photo.id }
}
