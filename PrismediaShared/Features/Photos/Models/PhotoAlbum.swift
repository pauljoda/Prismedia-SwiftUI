import Foundation

/// A collection that holds photos, or the folder a phone backs its photos up to.
struct PhotoAlbum: Decodable, Hashable, Identifiable, Sendable {
    let id: UUID
    var title: String
    let kind: PhotoAlbumKind
    /// Whether the person may rename or delete the album and remove photos from it.
    let canEdit: Bool
    /// Library folder a device backs up to.
    let location: String?
    let lastBackupAt: Date?
    let photoCount: Int
    let covers: [EntityThumbnail]

    private enum CodingKeys: String, CodingKey {
        case id, title, kind, canEdit, location, lastBackupAt, photoCount, covers
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        title = try container.decode(String.self, forKey: .title)
        kind = PhotoAlbumKind(code: try container.decode(String.self, forKey: .kind))
        canEdit = try container.decode(Bool.self, forKey: .canEdit)
        location = try container.decodeIfPresent(String.self, forKey: .location)
        lastBackupAt = try container.decodeIfPresent(Date.self, forKey: .lastBackupAt)
        photoCount = try container.decode(Int.self, forKey: .photoCount)
        covers = try container.decode([EntityThumbnail].self, forKey: .covers)
    }

    init(
        id: UUID, title: String, kind: PhotoAlbumKind, canEdit: Bool = false, location: String? = nil,
        lastBackupAt: Date? = nil, photoCount: Int, covers: [EntityThumbnail] = []
    ) {
        self.id = id
        self.title = title
        self.kind = kind
        self.canEdit = canEdit
        self.location = location
        self.lastBackupAt = lastBackupAt
        self.photoCount = photoCount
        self.covers = covers
    }
}
