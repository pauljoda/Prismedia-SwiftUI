/// Something to do with a whole album that first asks for details or a confirmation.
enum PhotoAlbumAction: Sendable {
    case rename(PhotoAlbum)
    case editRules(PhotoAlbum)
    case delete(PhotoAlbum)
}
