/// What decides which photos belong to an album.
enum PhotoAlbumKind: Hashable, Sendable {
    /// Photos added by hand.
    case album
    /// Photos that match rules.
    case smart
    /// Photos a device backed up.
    case device
    case unknown

    init(code: String) {
        self =
            switch code {
            case PrismediaContractCodes.PhotoAlbumKind.album: .album
            case PrismediaContractCodes.PhotoAlbumKind.smart: .smart
            case PrismediaContractCodes.PhotoAlbumKind.device: .device
            default: .unknown
            }
    }
}
