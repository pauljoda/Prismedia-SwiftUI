import CoreGraphics

/// Months as calendars, newest first, in rows of equal height.
struct PhotoMonthsLayout: Hashable, Sendable {
    struct Options: Hashable, Sendable {
        var width: CGFloat
        var columns: Int
        var gap: CGFloat
        var cellGap: CGFloat
        var headingHeight: CGFloat
        /// From 1 for Sunday.
        var firstWeekday: Int
    }

    let options: Options
    let blocks: [PhotoMonthBlock]
    let height: CGFloat

    init(_ days: [PhotoDay], options: Options) {
        self.options = options
        let months = PhotoMonth.grouping(days)
        let columns = max(1, options.columns)
        let width = (options.width - options.gap * CGFloat(columns - 1)) / CGFloat(columns)
        let cell = max(1, (width - options.cellGap * 6) / 7)
        var blocks: [PhotoMonthBlock] = []
        var top: CGFloat = 0
        for row in months.batches(of: columns) {
            let heights = row.map { month in
                let places = month.month.leadingDays(firstWeekday: options.firstWeekday) + month.month.length
                let weeks = CGFloat((places + 6) / 7)
                return options.headingHeight + weeks * cell + (weeks - 1) * options.cellGap
            }
            let height = heights.max() ?? 0
            for (column, month) in row.enumerated() {
                blocks.append(
                    PhotoMonthBlock(
                        month: month,
                        left: CGFloat(column) * (width + options.gap),
                        top: top,
                        width: width,
                        height: height,
                        cell: cell,
                        leading: month.month.leadingDays(firstWeekday: options.firstWeekday)))
            }
            top += height + options.gap
        }
        self.blocks = blocks
        height = max(0, top - options.gap)
    }

    /// Where each month is. Months in one row share their stretch of the page.
    var marks: [PhotoMark] {
        blocks.map { PhotoMark(month: $0.month.month, count: $0.month.count, top: $0.top, bottom: $0.bottom) }
    }

    /// The newest day of the month at an offset.
    func anchor(at offset: CGFloat) -> PhotoAnchor? {
        (blocks.first { $0.bottom > offset } ?? blocks.last).map { PhotoAnchor(date: $0.month.days[0].date) }
    }

    /// Where the month of an anchor is.
    func offset(of anchor: PhotoAnchor) -> CGFloat {
        guard let month = anchor.date?.localMonth else { return blocks.last?.top ?? 0 }
        return (blocks.first { $0.month.month <= month } ?? blocks.last)?.top ?? 0
    }
}
