/// One day in the timeline.
struct PhotoDay: Hashable, Sendable {
    /// Day where the photos were taken; nil for photos without a date.
    let date: LocalDay?
    /// Position of the day's first photo in the whole timeline.
    let start: Int
    /// Each photo's width as a percentage of its height.
    let shapes: [Int]

    var positions: Range<Int> { start..<start + shapes.count }
}
