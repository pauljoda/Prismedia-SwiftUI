import CoreGraphics

extension Array where Element: PhotoLayoutItem {
    /// Items of an ordered list that overlap a stretch of the page.
    func overlapping(from top: CGFloat, to bottom: CGFloat) -> ArraySlice<Element> {
        self[firstIndex(endingAfter: top)...].prefix { $0.top < bottom }
    }

    /// The first item that ends below an offset, or the count when all end above it.
    func firstIndex(endingAfter offset: CGFloat) -> Int {
        var low = 0
        var high = count
        while low < high {
            let middle = (low + high) / 2
            if self[middle].bottom > offset { high = middle } else { low = middle + 1 }
        }
        return low
    }
}

extension LocalDay? {
    /// Whether a day comes before another in the timeline. Photos without a date come last.
    func isNewer(than other: LocalDay?) -> Bool {
        guard let self else { return false }
        guard let other else { return true }
        return self > other
    }
}
