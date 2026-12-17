import XCTest

@testable import PrismediaCore

final class PhotoLayoutTests: XCTestCase {
    private let options = PhotoDaysLayout.Options(width: 400, rowHeight: 100, gap: 4, headingHeight: 30, sectionGap: 20)

    func testEveryPhotoIsKeptInOrderInRowsThatFillTheWidth() throws {
        let shapes = (0..<137).map { [133, 75, 178, 46, 500, 20, 100][$0 % 7] }
        let days = [
            PhotoDay(date: LocalDay("2026-12-12"), start: 0, shapes: shapes),
            PhotoDay(date: LocalDay("2026-12-01"), start: 137, shapes: [150]),
        ]
        var wide = options
        wide.width = 1000
        wide.rowHeight = 200
        let layout = PhotoDaysLayout(days, options: wide)

        XCTAssertEqual(layout.sections.flatMap(\.rows).flatMap { Array($0.positions) }, Array(0..<138))
        for row in layout.sections[0].rows where row.isFull {
            let last = try XCTUnwrap(layout.frames(of: row, in: layout.sections[0]).last)
            XCTAssertEqual(last.left + last.width, 1000)
            XCTAssertTrue((120...300).contains(row.height))
        }
        XCTAssertEqual(
            layout.sections[1].rows, [PhotoRow(top: 30, height: 200, positions: 137..<138, isFull: false)])
        XCTAssertEqual(layout.height, layout.sections[1].top + 230)
    }

    func testShortFinalRowsFillTheDayAndKeepTapPositions() throws {
        let days = [
            PhotoDay(date: LocalDay("2026-12-12"), start: 0, shapes: [100, 100, 100, 100, 100]),
            PhotoDay(date: nil, start: 5, shapes: [160, 160, 160, 160]),
        ]
        let layout = PhotoDaysLayout(days, options: options)
        XCTAssertEqual(layout.sections[0].rows.map(\.positions), [0..<5])
        XCTAssertEqual(layout.sections[1].rows.map(\.positions), [5..<7, 7..<9])
        for section in layout.sections {
            for row in section.rows {
                let last = try XCTUnwrap(layout.frames(of: row, in: section).last)
                XCTAssertEqual(last.left + last.width, options.width)
                let point = CGPoint(x: options.width - 1, y: section.top + row.top + 1)
                XCTAssertEqual(layout.photo(at: point), row.positions.last)
            }
        }
    }

    func testMixedPortraitsAndPanoramaCanBorrowFromTheEarlierRow() {
        let options = PhotoDaysLayout.Options(width: 402, rowHeight: 150, gap: 2, headingHeight: 44, sectionGap: 16)
        let day = PhotoDay(date: nil, start: 7, shapes: [100, 75, 75, 133, 46, 75, 178])
        let rows = PhotoDaysLayout([day], options: options).sections[0].rows
        XCTAssertTrue(rows.allSatisfy(\.isFull))
        XCTAssertEqual(rows.flatMap { Array($0.positions) }, Array(day.positions))
    }

    func testAPhotoWiderThanThePageGetsItsOwnRow() {
        let layout = PhotoDaysLayout([PhotoDay(date: nil, start: 0, shapes: [600, 600, 100])], options: options)
        XCTAssertEqual(layout.sections[0].rows.map(\.positions), [0..<1, 1..<2, 2..<3])
        XCTAssertEqual(layout.sections[0].rows.map(\.height), [67, 67, 100])
    }

    func testDaysWithFewPhotosShareLinesThatFillTheWidth() throws {
        var wide = options
        wide.width = 700
        wide.sharedDayWidth = 180
        let days = [[133, 133], [75], [133], [133], [133, 75, 133], [133]].reduce(into: [PhotoDay]()) {
            $0.append(PhotoDay(date: nil, start: $0.last?.positions.upperBound ?? 0, shapes: $1))
        }
        let layout = PhotoDaysLayout(days, options: wide)
        let lines = Dictionary(grouping: layout.sections, by: \.top).values.sorted { $0[0].top < $1[0].top }

        XCTAssertEqual(lines.map(\.count), [3, 3])
        for line in lines {
            let last = try XCTUnwrap(line.last)
            XCTAssertEqual(last.left + last.width, 700)
            XCTAssertEqual(Set(line.map(\.height)).count, 1)
        }
        // A day with one upright photo is as wide as its heading.
        XCTAssertEqual(lines[0][1].width, 180)
        XCTAssertEqual(layout.photos(from: lines[1][0].top, to: lines[1][0].bottom), 4..<9)
        let second = lines[1][1]
        XCTAssertEqual(layout.photo(at: CGPoint(x: second.left + 1, y: second.top + 31)), second.day.start)
    }

    func testPortraitDaysBreakBeforeTheirHeadingsOverflow() {
        var wide = options
        wide.width = 550
        wide.rowHeight = 150
        wide.sharedDayWidth = 192
        let days = (0..<3).map { PhotoDay(date: nil, start: $0, shapes: [75]) }
        let layout = PhotoDaysLayout(days, options: wide)
        XCTAssertEqual(layout.sections[0].top, layout.sections[1].top)
        XCTAssertGreaterThan(layout.sections[2].top, layout.sections[1].bottom)
        for section in layout.sections {
            XCTAssertLessThanOrEqual(section.left + section.width, wide.width)
            XCTAssertGreaterThanOrEqual(section.rows[0].height, wide.rowHeight)
        }
    }

    func testFindsThePhotosOfAStretchAndOfAPoint() {
        let layout = PhotoDaysLayout(days(), options: options)
        let second = layout.sections[1]
        XCTAssertEqual(layout.photos(from: second.top, to: second.bottom), second.day.positions)
        XCTAssertEqual(
            layout.photo(at: CGPoint(x: 1, y: second.top + second.rows[0].top + 1)), second.day.start)
        XCTAssertNil(layout.photo(at: CGPoint(x: 1, y: second.top + 1)))
        XCTAssertEqual(PhotoDaysLayout([], options: options).photos(from: 0, to: 100), 0..<0)
    }

    func testAnchorsSurviveAnotherSizeAndADayThatIsGone() throws {
        let layout = PhotoDaysLayout(days(), options: options)
        let anchor = try XCTUnwrap(layout.anchor(at: layout.sections[1].top + 5))
        var wide = options
        wide.width = 900
        let resized = PhotoDaysLayout(days(), options: wide)
        XCTAssertEqual(resized.offset(of: anchor), resized.sections[1].top + 5)

        let remaining = PhotoDaysLayout([days()[0], days()[2]], options: options)
        XCTAssertEqual(remaining.offset(of: anchor), remaining.sections[1].top)
    }

    func testMonthsAreCalendarsAndMarksFollowThem() {
        let months = PhotoMonthsLayout(
            days(),
            options: PhotoMonthsLayout.Options(
                width: 310, columns: 2, gap: 10, cellGap: 2, headingHeight: 40, firstWeekday: 1))
        XCTAssertEqual(months.blocks.map(\.month.month), [LocalMonth(year: 2026, month: 5), LocalMonth(year: 2026, month: 2)])
        // May 2026 starts on a Friday and needs six weeks; February fits in four.
        XCTAssertEqual(months.blocks.map(\.leading), [5, 0])
        XCTAssertEqual(months.blocks[0].height, months.blocks[1].height)

        let marks = PhotoDaysLayout(days(), options: options).marks
        XCTAssertEqual(marks.map(\.count), [9, 2, 1])
        XCTAssertNil(marks.last?.month)
    }

    func testEveryMonthHasItsPlaceOnTheTrackUpToTheEndOfThePage() {
        let month = LocalMonth(year: 2026, month: 5)
        let track = PhotoTrack(
            marks: [
                PhotoMark(month: month, count: 60, top: 0, bottom: 3000),
                PhotoMark(month: LocalMonth(year: 2026, month: 2), count: 2, top: 3020, bottom: 3200),
                PhotoMark(month: nil, count: 1, top: 3220, bottom: 3400),
            ], height: 3400, viewport: 700)
        for offset: CGFloat in [0, 260, 1990, 2400, 2699] {
            XCTAssertEqual(track.offset(at: track.position(at: offset)), offset, accuracy: 0.01)
        }
        // The last two months cannot reach the top of the screen.
        XCTAssertEqual(track.position(at: 0), 0)
        XCTAssertEqual(track.position(at: 2700), 3)
        XCTAssertLessThan(track.offset(at: 1), track.offset(at: 2))
        XCTAssertEqual(track.month(at: 3), 2)

        XCTAssertEqual(PhotoTrack.densities(of: track.marks).first, 1)
        XCTAssertLessThan(PhotoTrack.densities(of: track.marks)[1], 0.3)
    }

    private func days() -> [PhotoDay] {
        [
            PhotoDay(date: LocalDay("2026-05-02"), start: 0, shapes: [133, 133, 75, 100, 133, 133]),
            PhotoDay(date: LocalDay("2026-05-01"), start: 6, shapes: [133, 133, 75]),
            PhotoDay(date: LocalDay("2026-02-01"), start: 9, shapes: [133, 133]),
            PhotoDay(date: nil, start: 11, shapes: [133]),
        ]
    }
}
