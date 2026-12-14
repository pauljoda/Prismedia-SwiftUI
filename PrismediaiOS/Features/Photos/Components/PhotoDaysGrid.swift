import SwiftUI

/// The days near the visible part of the page, each at its exact place.
struct PhotoDaysGrid<Menu: View>: View {
    let layout: PhotoDaysLayout
    let visible: ClosedRange<CGFloat>
    let store: PhotoTimelineStore
    let selection: PhotoSelection
    /// Keeps headings away from the edges of a screen that the photos fill.
    let headingInset: CGFloat
    let open: (Int) -> Void
    let toggle: (Int, PhotoDay) -> Void
    let toggleDay: (PhotoDay) -> Void
    @ViewBuilder let menu: (EntityThumbnail, Int, PhotoDay) -> Menu

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(layout.sections.overlapping(from: visible.lowerBound, to: visible.upperBound), id: \.day.date) {
                section in
                heading(section)
                    .frame(width: section.width, height: layout.options.headingHeight)
                    .offset(x: section.left, y: section.top)
                ForEach(
                    section.rows.overlapping(
                        from: visible.lowerBound - section.top, to: visible.upperBound - section.top),
                    id: \.positions.lowerBound
                ) { row in
                    tiles(row, in: section)
                }
            }
        }
        .frame(width: layout.options.width, height: layout.height, alignment: .topLeading)
    }

    private func heading(_ section: PhotoSection) -> some View {
        let day = section.day
        return HStack(spacing: 0) {
            ViewThatFits(in: .horizontal) {
                Text(PhotoDateText.day(day.date))
                Text(PhotoDateText.day(day.date, isShort: true)).minimumScaleFactor(0.8)
            }
            .font(.subheadline.weight(.semibold))
            .lineLimit(1)
            Spacer(minLength: 0)
            if selection.isActive {
                Button {
                    toggleDay(day)
                } label: {
                    PhotoCheckmark(isSelected: selection.contains(day))
                        .frame(width: 44, height: layout.options.headingHeight)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Select \(PhotoDateText.day(day.date))")
                .accessibilityAddTraits(selection.contains(day) ? .isSelected : [])
            }
        }
        .padding(.horizontal, headingInset)
        .accessibilityAddTraits(.isHeader)
    }

    private func tiles(_ row: PhotoRow, in section: PhotoSection) -> some View {
        let frames = layout.frames(of: row, in: section)
        return ForEach(row.positions, id: \.self) { position in
            let frame = frames[position - row.positions.lowerBound]
            let photo = store.photo(at: position)
            PhotoTile(
                photo: photo,
                size: CGSize(width: frame.width, height: row.height),
                isSelecting: selection.isActive,
                isSelected: selection.contains(photo?.id)
            )
            .photoTile(at: position, of: store)
            .onTapGesture {
                if selection.isActive { toggle(position, section.day) } else { open(position) }
            }
            .contextMenu { if let photo, !selection.isActive { menu(photo, position, section.day) } }
            .offset(x: section.left + frame.left, y: section.top + row.top)
        }
    }
}
