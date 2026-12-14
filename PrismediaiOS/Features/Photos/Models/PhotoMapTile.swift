import CoreGraphics
import Foundation

/// What one square of the map shows, as lines and surfaces from 0 to 1.
///
/// Paths are never changed once they are read, so they can be drawn anywhere.
struct PhotoMapTile: @unchecked Sendable {
    struct Town: Hashable, Sendable {
        let name: String
        /// Zoom level from which the town has room for its name. Larger towns start earlier.
        let firstZoom: Double
        let position: CGPoint
    }

    private(set) var land: CGPath = CGMutablePath()
    private(set) var rivers: CGPath = CGMutablePath()
    private(set) var water: CGPath = CGMutablePath()
    private(set) var regions: CGPath = CGMutablePath()
    private(set) var borders: CGPath = CGMutablePath()
    /// Borders that not everyone agrees on.
    private(set) var disputedBorders: CGPath = CGMutablePath()
    private(set) var towns: [Town] = []

    /// Reads a Mapbox vector tile. See https://github.com/mapbox/vector-tile-spec.
    init(_ data: Data) throws {
        var reader = ProtobufReader(data)
        while let (field, type) = try reader.field() {
            guard field == 3 else {
                try reader.skip(type)
                continue
            }
            let layer = try VectorTileLayer(reader.message())
            switch layer.name {
            case "land": land = try layer.path()
            case "rivers": rivers = try layer.path()
            case "water": water = try layer.path()
            case "regions": regions = try layer.path()
            case "borders":
                borders = try layer.path { $0["settled"] == .flag(true) }
                disputedBorders = try layer.path { $0["settled"] != .flag(true) }
            case "places":
                towns = try layer.features.compactMap { feature in
                    let values = layer.values(of: feature)
                    guard case .text(let name)? = values["name"], let position = try layer.points(of: feature).first
                    else { return nil }
                    let firstZoom = if case .number(let zoom)? = values["from"] { zoom } else { 0.0 }
                    return Town(name: name, firstZoom: firstZoom, position: position)
                }
            default: break
            }
        }
    }
}
