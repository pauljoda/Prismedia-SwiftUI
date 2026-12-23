import SwiftUI

/// The days near the visible part of the page, each at its exact place.
struct PhotoDaysGrid<Menu: View>: View {
    let grid: PhotoGrid
    let store: PhotoTimelineStore
    let selection: PhotoSelection
    /// Keeps headings away from the edges of a screen that the photos fill.
    let headingInset: CGFloat
    /// Whether the menu offers to take photos out of the album that is shown.
    let canRemove: Bool
    let open: (Int) -> Void
    let toggle: (Int, PhotoDay) -> Void
    let toggleDay: (PhotoDay) -> Void
    @ViewBuilder let menu: (EntityThumbnail, Int, PhotoDay) -> Menu

    var body: some View {
        let layout = grid.days
        let visible = grid.drawnPart
        ZStack(alignment: .topLeading) {
            ForEach(layout.sections.overlapping(from: visible.lowerBound, to: visible.upperBound), id: \.day.date) {
                section in
                PhotoDayHeading(
                    day: section.day, height: layout.options.headingHeight, inset: headingInset,
                    selection: selection, toggle: toggleDay
                )
                .equatable()
                .frame(width: section.width, height: layout.options.headingHeight)
                .offset(x: section.left, y: section.top)
                ForEach(
                    section.rows.overlapping(
                        from: visible.lowerBound - section.top, to: visible.upperBound - section.top),
                    id: \.positions.lowerBound
                ) { row in
                    PhotoDayRow(
                        row: row, section: section, gap: layout.options.gap, store: store, selection: selection,
                        canRemove: canRemove, open: open, toggle: toggle, menu: menu
                    )
                    .equatable()
                    .offset(x: section.left, y: section.top + row.top)
                }
            }
        }
        .frame(width: layout.options.width, height: layout.height, alignment: .topLeading)
        .task(id: store.need(grid.neededPhotos)) {
            try? await Task.sleep(for: .milliseconds(60))
            guard !Task.isCancelled else { return }
            await store.loadPhotos(at: grid.neededPhotos)
        }
    }
}
