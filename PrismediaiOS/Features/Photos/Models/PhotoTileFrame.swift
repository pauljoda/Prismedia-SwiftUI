import CoreGraphics

/// Where a photo is in its row.
struct PhotoTileFrame: Hashable, Sendable {
    let left: CGFloat
    let width: CGFloat
}
