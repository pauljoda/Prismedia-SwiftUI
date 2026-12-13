import CoreGraphics

/// A calendar month placed on the page.
struct PhotoMonthBlock: Hashable, Sendable, PhotoLayoutItem {
    let month: PhotoMonth
    let left: CGFloat
    let top: CGFloat
    let width: CGFloat
    let height: CGFloat
    /// Width and height of one day.
    let cell: CGFloat
    /// Empty places before the first day of the month.
    let leading: Int
}
