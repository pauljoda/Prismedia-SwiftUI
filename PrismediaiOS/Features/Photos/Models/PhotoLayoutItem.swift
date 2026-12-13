import CoreGraphics

/// Something placed on a page at a known distance from its top.
protocol PhotoLayoutItem {
    var top: CGFloat { get }
    var height: CGFloat { get }
}

extension PhotoLayoutItem {
    var bottom: CGFloat { top + height }
}
