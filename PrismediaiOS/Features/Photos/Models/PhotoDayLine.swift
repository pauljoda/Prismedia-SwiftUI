import CoreGraphics

/// Days with only a few photos beside each other, as tall as it takes to end at the right edge.
struct PhotoDayLine {
    /// How much taller than wanted a line may become before it rather ends early.
    static let growth: CGFloat = 1.4

    let options: PhotoDaysLayout.Options
    var days: [PhotoDay] = []

    init(_ options: PhotoDaysLayout.Options) { self.options = options }

    var isFilled: Bool { fillingHeight(of: days) <= options.rowHeight }

    /// Whether the line lands closer to the wanted height if another day starts the next one.
    func isBetter(without day: PhotoDay) -> Bool {
        guard !days.isEmpty else { return false }
        // Portrait photos can shrink more than their headings. If the headings alone cannot fit,
        // adding this day would collapse every photo in the line to a single point.
        if CGFloat(days.count + 1) * least + CGFloat(days.count) * options.sectionGap > options.width {
            return true
        }
        let height = fillingHeight(of: days + [day])
        return height < options.rowHeight
            && fillingHeight(of: days) - options.rowHeight < options.rowHeight - height
    }

    func sections(top: CGFloat) -> [PhotoSection] {
        let filling = fillingHeight(of: days)
        let isFull = filling <= options.rowHeight * Self.growth
        let exact = isFull ? filling : options.rowHeight
        let height = max(1, exact.rounded())
        var left: CGFloat = 0
        return days.map { day in
            let photos = width(of: day, height: exact)
            let width = max(photos, least)
            // Rounding the edges instead of the widths keeps the last one at the edge of the page.
            let edges = (left.rounded(), (left + width).rounded())
            left += width + options.sectionGap
            let row = PhotoRow(
                top: options.headingHeight, height: height, positions: day.positions, isFull: photos >= least)
            return PhotoSection(
                day: day, top: top, left: edges.0, width: edges.1 - edges.0, height: row.bottom, rows: [row])
        }
    }

    private var least: CGFloat { options.sharedDayWidth ?? 0 }

    private func width(of day: PhotoDay, height: CGFloat) -> CGFloat {
        shape(of: day) * height + options.gap * CGFloat(day.shapes.count - 1)
    }

    private func shape(of day: PhotoDay) -> CGFloat { CGFloat(day.shapes.reduce(0, +)) / 100 }

    /// The height at which days reach from one edge of the page to the other, infinite if they cannot.
    private func fillingHeight(of days: [PhotoDay]) -> CGFloat {
        var available = options.width - options.sectionGap * CGFloat(days.count - 1)
        // Days narrower than their heading keep its width, so only the others grow and shrink.
        var flexible = days
        while !flexible.isEmpty {
            let gaps = options.gap * CGFloat(flexible.reduce(0) { $0 + $1.shapes.count - 1 })
            let height = (available - gaps) / flexible.reduce(0) { $0 + shape(of: $1) }
            let wide = flexible.filter { width(of: $0, height: height) >= least }
            if wide.count == flexible.count { return height }
            available -= least * CGFloat(flexible.count - wide.count)
            flexible = wide
        }
        return available < 0 ? 0 : .infinity
    }
}
