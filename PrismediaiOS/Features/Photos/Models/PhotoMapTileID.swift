/// One square of the map at a zoom level, counted from the north-west corner of the world.
struct PhotoMapTileID: Hashable, Sendable {
    enum Layer: Hashable, Sendable {
        /// Land, water, and borders.
        case outlines
        /// Names of towns.
        case labels

        var code: String {
            switch self {
            case .outlines: PrismediaContractCodes.MapLayer.outlines
            case .labels: PrismediaContractCodes.MapLayer.labels
            }
        }

        /// The deepest zoom level the server has. Closer in, its tiles are enlarged.
        var deepestZoom: Int {
            switch self {
            case .outlines: 6
            case .labels: 7
            }
        }
    }

    let layer: Layer
    let zoom: Int
    let column: Int
    let row: Int

    /// The square twice as wide that this one is a quarter of.
    var parent: PhotoMapTileID? {
        zoom == 0 ? nil : PhotoMapTileID(layer: layer, zoom: zoom - 1, column: column / 2, row: row / 2)
    }
}
