/// The tile of one photo among all that are on screen, which may be several times on different pages.
struct PhotoTileID: Hashable {
    private let store: ObjectIdentifier
    private let position: Int

    @MainActor
    init(store: PhotoTimelineStore, position: Int) {
        self.store = ObjectIdentifier(store)
        self.position = position
    }
}
