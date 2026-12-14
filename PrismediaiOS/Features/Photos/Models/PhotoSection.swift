import CoreGraphics

/// A day and the rows that show it.
struct PhotoSection: Hashable, Sendable, PhotoLayoutItem {
    let day: PhotoDay
    let top: CGFloat
    /// Distance from the left edge of the page, for days that stand beside others.
    let left: CGFloat
    let width: CGFloat
    let height: CGFloat
    let rows: [PhotoRow]
}
