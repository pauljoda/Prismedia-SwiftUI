import SwiftUI

/// Months as calendars, each day with photos shown by one of them.
struct PhotoMonthsGrid: View {
    let grid: PhotoGrid
    let store: PhotoTimelineStore
    let open: (LocalDay) -> Void

    var body: some View {
        let layout = grid.months
        let visible = grid.drawnPart
        let blocks = layout.blocks.overlapping(from: visible.lowerBound, to: visible.upperBound)
        ZStack(alignment: .topLeading) {
            ForEach(blocks, id: \.month.month) { block in
                PhotoMonthCalendar(block: block, options: layout.options, store: store, open: open)
                    .offset(x: block.left, y: block.top)
            }
        }
        .frame(width: layout.options.width, height: layout.height, alignment: .topLeading)
        .task(id: store.need(blocks.map(\.month.month))) {
            try? await Task.sleep(for: .milliseconds(60))
            guard !Task.isCancelled else { return }
            await store.loadCovers(for: blocks.flatMap { $0.month.days.compactMap(\.date) })
        }
    }
}
