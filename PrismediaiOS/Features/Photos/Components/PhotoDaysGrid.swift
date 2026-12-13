import SwiftUI

/// The days near the visible part of the page, each at its exact place.
struct PhotoDaysGrid<Menu: View>: View {
    let layout: PhotoDaysLayout
    let visible: ClosedRange<CGFloat>
    let store: PhotoTimelineStore
    let selection: PhotoSelection
    let namespace: Namespace.ID
    let open: (Int) -> Void
    let toggle: (Int, PhotoDay) -> Void
    let toggleDay: (PhotoDay) -> Void
    @ViewBuilder let menu: (EntityThumbnail, Int, PhotoDay) -> Menu

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(layout.sections.overlapping(from: visible.lowerBound, to: visible.upperBound), id: \.day.date) {
                section in
                heading(section.day)
                    .frame(width: layout.options.width, height: layout.options.headingHeight)
                    .offset(y: section.top)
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

    private func heading(_ day: PhotoDay) -> some View {
        HStack {
            Text(PhotoDateText.day(day.date))
                .font(.subheadline.weight(.semibold))
            Spacer()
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
        .padding(.horizontal, layout.options.width < PhotoGrid.wideWidth ? PrismediaSpacing.large : 0)
        .accessibilityAddTraits(.isHeader)
    }

    private func tiles(_ row: PhotoRow, in section: PhotoSection) -> some View {
        let frames = layout.frames(of: row, in: section.day)
        return ForEach(row.positions, id: \.self) { position in
            let frame = frames[position - row.positions.lowerBound]
            let photo = store.photo(at: position)
            PhotoTile(
                photo: photo,
                size: CGSize(width: frame.width, height: row.height),
                isSelecting: selection.isActive,
                isSelected: selection.contains(photo?.id)
            )
            .matchedTransitionSource(id: position, in: namespace)
            .onTapGesture {
                if selection.isActive { toggle(position, section.day) } else { open(position) }
            }
            .contextMenu { if let photo, !selection.isActive { menu(photo, position, section.day) } }
            .offset(x: frame.left, y: section.top + row.top)
        }
    }
}
