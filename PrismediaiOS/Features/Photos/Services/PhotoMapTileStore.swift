import CoreGraphics
import Foundation

/// The tiles of the map that were read so far. Missing ones load as soon as they are asked for.
@MainActor
final class PhotoMapTileStore {
    private static let limit = 160
    /// How long to wait before a tile that could not be read is asked for again.
    private static let pause = Duration.seconds(4)

    /// Called after a tile arrived.
    var onLoad: () -> Void = {}
    private let service: any PhotoMapLoading
    private var tiles: [PhotoMapTileID: PhotoMapTile] = [:]
    /// Least recently used first.
    private var order: [PhotoMapTileID] = []
    private var loads: [PhotoMapTileID: Task<Void, Never>] = [:]
    private var failures: [PhotoMapTileID: ContinuousClock.Instant] = [:]

    init(service: any PhotoMapLoading) {
        self.service = service
    }

    /// The tiles that cover a part of the flat map, with enlarged ones where the right ones are still missing.
    func pieces(_ layer: PhotoMapTileID.Layer, zoom: Double, in area: CGRect) -> [PhotoMapDrawing.Piece] {
        let level = min(layer.deepestZoom, max(0, Int(zoom.rounded(.down))))
        let count = 1 << level
        let side = 1 / Double(count)
        var pieces: [PhotoMapDrawing.Piece] = []
        let rows =
            max(
                0, Int((area.minY / side).rounded(.down)))...max(
                0, min(count, Int((area.maxY / side).rounded(.up))) - 1)
        let columns = Int((area.minX / side).rounded(.down))..<Int((area.maxX / side).rounded(.up))
        for row in rows where row < count {
            for column in columns {
                let wrapped = ((column % count) + count) % count
                let id = PhotoMapTileID(layer: layer, zoom: level, column: wrapped, row: row)
                let square = CGRect(x: Double(column) * side, y: Double(row) * side, width: side, height: side)
                if let tile = tile(id) {
                    pieces.append(.init(tile: tile, square: square, clip: nil))
                } else if let (ancestor, levels) = ancestor(of: id) {
                    let scale = 1 << levels
                    let origin = CGPoint(
                        x: square.minX - Double(wrapped % scale) * side, y: square.minY - Double(row % scale) * side)
                    let size = side * Double(scale)
                    pieces.append(
                        .init(
                            tile: ancestor, square: CGRect(origin: origin, size: CGSize(width: size, height: size)),
                            clip: square))
                }
            }
        }
        // Enlarged tiles go below, so that they never cover better ones.
        return pieces.filter { $0.clip != nil } + pieces.filter { $0.clip == nil }
    }

    private func tile(_ id: PhotoMapTileID) -> PhotoMapTile? {
        if let tile = tiles[id] {
            order.removeAll { $0 == id }
            order.append(id)
            return tile
        }
        load(id)
        return nil
    }

    private func ancestor(of id: PhotoMapTileID) -> (tile: PhotoMapTile, levels: Int)? {
        var (current, levels) = (id, 0)
        while let parent = current.parent {
            (current, levels) = (parent, levels + 1)
            if let tile = tiles[current] { return (tile, levels) }
        }
        return nil
    }

    private func load(_ id: PhotoMapTileID) {
        guard loads[id] == nil, failures[id].map({ $0.duration(to: .now) > Self.pause }) ?? true else { return }
        loads[id] = Task { [service] in
            do {
                let tile = try await service.mapTile(id)
                tiles[id] = tile
                order.append(id)
                failures[id] = nil
                while order.count > Self.limit { tiles[order.removeFirst()] = nil }
            } catch {
                failures[id] = .now
            }
            loads[id] = nil
            if failures[id] == nil { onLoad() }
        }
    }
}
