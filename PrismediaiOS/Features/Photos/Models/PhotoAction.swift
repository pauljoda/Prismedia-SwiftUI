/// Something to do with photos that first asks for details or a confirmation.
enum PhotoAction: Sendable {
    case edit([EntityThumbnail])
    case addToAlbum([EntityThumbnail])
    case delete([EntityThumbnail])
}
