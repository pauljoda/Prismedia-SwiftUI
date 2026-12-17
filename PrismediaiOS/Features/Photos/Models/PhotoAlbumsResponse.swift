struct PhotoAlbumsResponse: Decodable, Sendable {
    let albums: [PhotoAlbum]
}
