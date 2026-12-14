import CoreGraphics

/// The months of a page as a track that gives each of them an equal share. Positions are a month's index plus
/// how far through the month the page is.
struct PhotoTrack: Hashable, Sendable {
    /// Photos in a month that make it a busy one, even where every other month has fewer.
    private static let busyMonth = 30

    var marks: [PhotoMark] = []
    /// Height of the page.
    var height: CGFloat = 0
    /// Height of the screen.
    var viewport: CGFloat = 0

    var isScrollable: Bool { !marks.isEmpty && height > viewport }

    /// How many photos each month has, from 0 to 1. Months from the 90th percentile up are all 1, so that one
    /// busy month does not hide the differences between the others.
    static func densities(of marks: [PhotoMark]) -> [Double] {
        let counts = marks.map(\.count).sorted()
        guard !counts.isEmpty else { return [] }
        let full = max(busyMonth, counts[Int(Double(counts.count - 1) * 0.9)])
        return marks.map { pow(min(1, Double($0.count) / Double(full)), 0.65) }
    }

    /// Where the page is on the track. The top of the screen counts, except over the last two screens. There the
    /// spot moves down to the end of the page, so the months that cannot reach the top have their place as well.
    func position(at offset: CGFloat) -> CGFloat {
        let ending = ending
        let spot = min(height, offset <= ending.start ? offset : ending.start + (offset - ending.start) * ending.pace)
        guard let index = marks.firstIndex(where: { spot < $0.bottom }) ?? marks.indices.last else { return 0 }
        let mark = marks[index]
        return CGFloat(index) + min(1, max(0, (spot - mark.top) / max(1, mark.bottom - mark.top)))
    }

    /// How far down the page is at a position on the track.
    func offset(at position: CGFloat) -> CGFloat {
        guard let index = month(at: position) else { return 0 }
        let mark = marks[index]
        let spot = mark.top + min(1, max(0, position - CGFloat(index))) * (mark.bottom - mark.top)
        let ending = ending
        return spot <= ending.start ? spot : ending.start + (spot - ending.start) / ending.pace
    }

    /// The index of the month at a position on the track.
    func month(at position: CGFloat) -> Int? {
        marks.isEmpty ? nil : min(marks.count - 1, max(0, Int(position)))
    }

    /// Where the last two screens start, and how many points of months each of their points stands for.
    private var ending: (start: CGFloat, pace: CGFloat) {
        let last = max(0, height - viewport)
        let start = max(0, last - viewport)
        return (start, last > start ? (height - start) / (last - start) : 1)
    }
}
