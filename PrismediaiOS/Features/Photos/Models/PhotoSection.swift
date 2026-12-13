import CoreGraphics

/// A day and the rows that show it.
struct PhotoSection: Hashable, Sendable, PhotoLayoutItem {
    let day: PhotoDay
    let top: CGFloat
    let height: CGFloat
    let rows: [PhotoRow]
}
