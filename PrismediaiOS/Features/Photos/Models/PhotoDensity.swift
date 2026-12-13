import CoreGraphics

/// How large photos are, from a few to a row down to many.
struct PhotoDensity: RawRepresentable, Hashable, Sendable {
    static let range = 1...5
    static let initial = PhotoDensity(rawValue: 3)

    let rawValue: Int

    init(rawValue: Int) {
        self.rawValue = min(Self.range.upperBound, max(Self.range.lowerBound, rawValue))
    }

    var larger: PhotoDensity? { rawValue > Self.range.lowerBound ? PhotoDensity(rawValue: rawValue - 1) : nil }
    var smaller: PhotoDensity? { rawValue < Self.range.upperBound ? PhotoDensity(rawValue: rawValue + 1) : nil }

    /// Height that rows of photos aim for.
    func rowHeight(width: CGFloat) -> CGFloat {
        let heights: [CGFloat] = width < PhotoGrid.wideWidth ? [300, 210, 150, 105, 72] : [340, 260, 200, 150, 105]
        return heights[rawValue - 1]
    }
}
