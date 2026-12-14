import SwiftUI

/// The name of each year where it starts on the track, leaving out those that would overlap the one above.
struct PhotoTrackYears: View {
    let marks: [PhotoMark]
    /// Height of the track.
    let length: CGFloat
    /// The part of the track that a handle covers.
    let covered: ClosedRange<CGFloat>

    private static let height: CGFloat = 20

    var body: some View {
        ZStack(alignment: .topTrailing) {
            ForEach(labels, id: \.year) { label in
                Text(verbatim: String(label.year))
                    .font(.caption2.monospacedDigit())
                    .fixedSize()
                    .frame(height: Self.height)
                    .offset(y: label.top - Self.height / 2)
                    .opacity(covered.contains(label.top) ? 0 : 1)
            }
        }
        .frame(height: length, alignment: .topTrailing)
    }

    private var labels: [(year: Int, top: CGFloat)] {
        var labels: [(year: Int, top: CGFloat)] = []
        var last: Int?
        for (index, mark) in marks.enumerated() {
            guard let year = mark.month?.year, year != last else { continue }
            last = year
            let top = CGFloat(index) / CGFloat(marks.count) * length
            if let above = labels.last, top - above.top < Self.height + 2 { continue }
            labels.append((year, top))
        }
        return labels
    }
}
