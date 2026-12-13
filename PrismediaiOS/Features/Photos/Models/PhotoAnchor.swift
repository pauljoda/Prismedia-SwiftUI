import CoreGraphics

/// A spot in the timeline that survives a change of size, view, or contents.
struct PhotoAnchor: Hashable, Sendable {
    let date: LocalDay?
    /// Position of the photo within its day.
    var index = 0
    /// How far the spot is below the top of that photo's row, or of the day's heading for the first one.
    var delta: CGFloat = 0
}
