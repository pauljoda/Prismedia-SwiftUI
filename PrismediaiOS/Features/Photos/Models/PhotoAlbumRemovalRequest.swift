import Foundation

struct PhotoAlbumRemovalRequest: Encodable, Sendable {
    let entityIds: [UUID]
}
