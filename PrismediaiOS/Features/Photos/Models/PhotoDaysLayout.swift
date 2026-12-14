import CoreGraphics

/// Every day as rows of equally tall photos that keep their own shape. On wide pages, days with only a few
/// photos stand side by side. Because shapes are known before the
/// photos load, positions are exact and nothing moves while scrolling.
struct PhotoDaysLayout: Hashable, Sendable {
    struct Options: Hashable, Sendable {
        var width: CGFloat
        /// Height rows aim for. Full rows grow or shrink a little so that they end at the right edge.
        var rowHeight: CGFloat
        var gap: CGFloat
        var headingHeight: CGFloat
        var sectionGap: CGFloat
        /// Least width of a day that shares its line with others. Only days that fill less than a row do, and
        /// none when this is nil.
        var sharedDayWidth: CGFloat?
    }

    let options: Options
    let sections: [PhotoSection]
    let height: CGFloat

    init(_ days: [PhotoDay], options: Options) {
        self.options = options
        var sections: [PhotoSection] = []
        var top: CGFloat { sections.last.map { $0.bottom + options.sectionGap } ?? 0 }
        var line = PhotoDayLine(options)

        func closeLine(growing: Bool) {
            sections += line.sections(top: top, growing: growing)
            line.days = []
        }

        for day in days {
            let rows = Self.rows(of: day, options)
            if options.sharedDayWidth != nil, rows.count == 1, !rows[0].isFull {
                if line.isBetter(without: day) { closeLine(growing: true) }
                line.days.append(day)
                if line.isFilled { closeLine(growing: true) }
            } else {
                closeLine(growing: false)
                sections.append(
                    PhotoSection(
                        day: day, top: top, left: 0, width: options.width,
                        height: rows.last?.bottom ?? options.headingHeight, rows: rows))
            }
        }
        closeLine(growing: false)
        self.sections = sections
        height = sections.last?.bottom ?? 0
    }

    private static func rows(of day: PhotoDay, _ options: Options) -> [PhotoRow] {
        var rows: [PhotoRow] = []
        var top = options.headingHeight
        var first = 0
        var shapes: CGFloat = 0

        func close(at end: Int, height: CGFloat, isFull: Bool) {
            let height = max(1, height.rounded())
            rows.append(
                PhotoRow(top: top, height: height, positions: day.start + first..<day.start + end, isFull: isFull))
            top += height + options.gap
            first = end
            shapes = 0
        }

        for (index, percentage) in day.shapes.enumerated() {
            let shape = CGFloat(percentage) / 100
            let before = index - first
            let heightWith = (options.width - options.gap * CGFloat(before)) / (shapes + shape)
            if heightWith > options.rowHeight {
                shapes += shape
                continue
            }

            // The row is full. Keep this photo in it unless leaving it out lands closer to the wanted height.
            let heightWithout =
                before > 0 ? (options.width - options.gap * CGFloat(before - 1)) / shapes : .infinity
            if heightWithout - options.rowHeight >= options.rowHeight - heightWith {
                close(at: index + 1, height: heightWith, isFull: true)
                continue
            }
            close(at: index, height: heightWithout, isFull: true)
            if options.width / shape <= options.rowHeight {
                close(at: index + 1, height: options.width / shape, isFull: true)
            } else {
                shapes = shape
            }
        }
        if first < day.shapes.count { close(at: day.shapes.count, height: options.rowHeight, isFull: false) }
        return rows
    }

    /// Left edge, from the one of the day, and width of each photo in a row, in whole points.
    func frames(of row: PhotoRow, in section: PhotoSection) -> [PhotoTileFrame] {
        let day = section.day
        let shapes = day.shapes[row.positions.lowerBound - day.start..<row.positions.upperBound - day.start]
            .map { CGFloat($0) }
        let total = shapes.reduce(0, +)
        let available =
            row.isFull ? section.width - options.gap * CGFloat(shapes.count - 1) : total / 100 * row.height
        var passed: CGFloat = 0
        return shapes.enumerated().map { index, shape in
            let left = passed / total * available
            passed += shape
            return PhotoTileFrame(
                left: left.rounded() + options.gap * CGFloat(index),
                width: (passed / total * available).rounded() - left.rounded())
        }
    }

    /// Positions of the photos that a stretch of the page shows.
    func photos(from top: CGFloat, to bottom: CGFloat) -> Range<Int> {
        let visible = sections.overlapping(from: top, to: bottom)
        guard let first = visible.first, let last = visible.last else { return 0..<0 }
        let start = first.rows.overlapping(from: top - first.top, to: bottom - first.top).first?.positions.lowerBound
        let end = last.rows.overlapping(from: top - last.top, to: bottom - last.top).last?.positions.upperBound
        let lower = start ?? first.day.start
        return lower..<max(lower, end ?? last.day.start)
    }

    /// The position of the photo at a point, or nil between photos.
    func photo(at point: CGPoint) -> Int? {
        guard
            let section = sections.overlapping(from: point.y, to: point.y + 1)
                .first(where: { $0.left <= point.x && point.x <= $0.left + $0.width }),
            let row = section.rows.overlapping(from: point.y - section.top, to: point.y - section.top + 1).first,
            let index = frames(of: row, in: section)
                .firstIndex(where: { $0.left <= point.x - section.left && point.x - section.left <= $0.left + $0.width }
                )
        else { return nil }
        return row.positions.lowerBound + index
    }

    /// The day and row that hold a photo.
    func placement(of position: Int) -> (section: PhotoSection, row: PhotoRow)? {
        guard let section = sections.first(where: { $0.day.positions.contains(position) }),
            let row = section.rows.first(where: { $0.positions.contains(position) })
        else { return nil }
        return (section, row)
    }

    /// Where each month starts and ends. The space after a month belongs to the next.
    var marks: [PhotoMark] {
        sections.reduce(into: []) { marks, section in
            let month = section.day.date?.localMonth
            if let last = marks.last, last.month == month {
                marks[marks.count - 1].count += section.day.shapes.count
                marks[marks.count - 1].bottom = section.bottom
            } else {
                marks.append(
                    PhotoMark(month: month, count: section.day.shapes.count, top: section.top, bottom: section.bottom))
            }
        }
    }

    func anchor(at offset: CGFloat) -> PhotoAnchor? {
        guard !sections.isEmpty else { return nil }
        let section = sections[min(sections.firstIndex(endingAfter: offset), sections.count - 1)]
        let row = section.rows[min(section.rows.firstIndex(endingAfter: offset - section.top), section.rows.count - 1)]
        let index = row.positions.lowerBound - section.day.start
        return PhotoAnchor(
            date: section.day.date, index: index, delta: offset - section.top - (index == 0 ? 0 : row.top))
    }

    /// Where an anchor is. Falls back to the next older day when its day is gone.
    func offset(of anchor: PhotoAnchor) -> CGFloat {
        guard let section = sections.first(where: { !($0.day.date.isNewer(than: anchor.date)) }) ?? sections.last
        else { return 0 }
        guard section.day.date == anchor.date else { return section.top }
        guard anchor.index > 0 else { return section.top + anchor.delta }
        let position = section.day.start + anchor.index
        let row = section.rows.first { $0.positions.upperBound > position } ?? section.rows[section.rows.count - 1]
        return section.top + row.top + anchor.delta
    }
}
