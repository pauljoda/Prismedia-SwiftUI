import CoreGraphics

/// The stretch of the page that shows one month, or the photos without a date.
struct PhotoMark: Hashable, Sendable {
    let month: LocalMonth?
    var count: Int
    let top: CGFloat
    var bottom: CGFloat
}
