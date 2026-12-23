import Foundation
import Observation

/// The timeline placed on the page at its current size, and how far down the page is.
@Observable
@MainActor
final class PhotoGrid {
    /// Width from which photos get more space around them and months stand side by side.
    nonisolated static let wideWidth: CGFloat = 600

    private static let step: CGFloat = 200

    private(set) var arrangement = PhotoArrangement.days
    private(set) var days = PhotoDaysLayout(
        [], options: .init(width: 0, rowHeight: 1, gap: 0, headingHeight: 0, sectionGap: 0))
    private(set) var months = PhotoMonthsLayout(
        [], options: .init(width: 0, columns: 1, gap: 0, cellGap: 0, headingHeight: 0, firstWeekday: 1))
    private(set) var marks: [PhotoMark] = []
    /// How many photos each of the marks has, from 0 to 1.
    private(set) var densities: [Double] = []
    /// Distance of the top edge of the screen from the start of the timeline. Changes with every frame while
    /// scrolling, so only small views may read it.
    private(set) var offset: CGFloat = 0
    /// Height of the screen.
    private(set) var viewport: CGFloat = 0
    /// Whether the page moves.
    var isScrolling = false
    /// The part of the page that is on screen, in steps of ``step``, so that scrolling rarely changes it.
    private var steps = 0...6

    var height: CGFloat { arrangement == .days ? days.height : months.height }
    var track: PhotoTrack { PhotoTrack(marks: marks, height: height, viewport: viewport) }

    /// The part of the page to draw. It has a screen more on each side, so that photos are there before they scroll
    /// into view.
    var drawnPart: ClosedRange<CGFloat> { part(margin: max(Self.step * 2, viewport)) }

    /// Positions of the photos to load now.
    var neededPhotos: Range<Int> {
        guard arrangement == .days else { return 0..<0 }
        let part = part(margin: Self.step * 2)
        return days.photos(from: part.lowerBound, to: part.upperBound)
    }

    /// Follows the page as it scrolls.
    func scroll(to offset: CGFloat, viewport: CGFloat) {
        self.offset = offset
        if self.viewport != viewport { self.viewport = viewport }
        let first = Int((offset / Self.step).rounded(.down))
        let last = Int(((offset + viewport) / Self.step).rounded(.up))
        if steps != first...max(first, last) { steps = first...max(first, last) }
    }

    private func part(margin: CGFloat) -> ClosedRange<CGFloat> {
        CGFloat(steps.lowerBound) * Self.step - margin...CGFloat(steps.upperBound) * Self.step + margin
    }

    /// Lays the timeline out again.
    /// - Parameter isWide: Whether the screen leaves room around the photos.
    /// - Parameter point: Distance from the top of the screen of the spot that should stay where it is.
    /// - Returns: How far down the page now has to be.
    func layOut(
        _ timeline: PhotoTimeline, width: CGFloat, isWide: Bool, density: PhotoDensity, arrangement: PhotoArrangement,
        headingHeight: CGFloat, minimumDayWidth: CGFloat, keeping point: CGFloat = 0
    ) -> CGFloat {
        let anchor = anchor(at: offset + point)
        self.arrangement = arrangement
        switch arrangement {
        case .days:
            days = PhotoDaysLayout(
                timeline.days,
                options: .init(
                    width: width,
                    rowHeight: density.rowHeight(width: width),
                    gap: isWide ? 4 : 2,
                    headingHeight: headingHeight,
                    sectionGap: isWide ? 24 : 16,
                    sharedDayWidth: isWide && width >= minimumDayWidth * 2 ? minimumDayWidth : nil))
            marks = days.marks
        case .months:
            months = PhotoMonthsLayout(
                timeline.days,
                options: .init(
                    width: width,
                    columns: max(1, Int(width / 420)),
                    gap: 28,
                    cellGap: 3,
                    headingHeight: headingHeight,
                    firstWeekday: Calendar.current.firstWeekday))
            marks = months.marks
        }
        densities = PhotoTrack.densities(of: marks)
        guard let anchor, offset + point > 0 else { return offset }
        return max(0, position(of: anchor) - point)
    }

    /// Where a day starts.
    func position(of day: LocalDay?) -> CGFloat {
        position(of: PhotoAnchor(date: day))
    }

    /// The spot at the top of the screen, or nil at the start of the page.
    var top: PhotoAnchor? { offset > 0 ? anchor(at: offset) : nil }

    private func anchor(at offset: CGFloat) -> PhotoAnchor? {
        arrangement == .days ? days.anchor(at: offset) : months.anchor(at: offset)
    }

    func position(of anchor: PhotoAnchor) -> CGFloat {
        arrangement == .days ? days.offset(of: anchor) : months.offset(of: anchor)
    }
}
