import CoreGraphics

/// One row of photos.
struct PhotoRow: Hashable, Sendable, PhotoLayoutItem {
    /// Distance from the top of the day.
    let top: CGFloat
    let height: CGFloat
    /// Positions of its photos in the whole timeline.
    let positions: Range<Int>
    /// Whether the row spans the full width, unlike the last row of most days.
    let isFull: Bool
}
