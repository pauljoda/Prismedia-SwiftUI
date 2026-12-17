import SwiftUI

/// The days near the visible part of the page, each at its exact place.
struct PhotoDaysGrid<Menu: View>: View {
    @Environment(\.dynamicTypeSize) private var typeSize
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

    private var headingLayout: AnyLayout {
        if typeSize.isAccessibilitySize {
            AnyLayout(VStackLayout(alignment: .leading, spacing: PrismediaSpacing.extraExtraSmall))
        } else {
            AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: PrismediaSpacing.small))
        }
    }

    private func heading(_ section: PhotoSection) -> some View {
        let day = section.day
        let total = day.shapes.count
        let picked = selection.count(on: day)
        let selected = picked == total
        let date = PhotoDateText.day(day.date)
        let symbol = selected ? "checkmark.circle.fill" : (picked > 0 ? "minus.circle.fill" : "checkmark.circle")
        return HStack(spacing: PrismediaSpacing.small) {
            headingLayout {
                ViewThatFits(in: .horizontal) {
                    Text(date)
                    Text(PhotoDateText.day(day.date, isShort: true))
                    Text(day.date.map(PhotoDateText.date) ?? PhotoDateText.noDate)
                    Text(day.date.map { $0.date.formatted(Date.FormatStyle(timeZone: LocalDateTime.timeZone)
                        .day().month(.defaultDigits).year()) } ?? PhotoDateText.noDate)
                        .minimumScaleFactor(0.75)
                }
                .font(.headline)
                .lineLimit(1)
                .accessibilityLabel(date)
                .accessibilityAddTraits(.isHeader)
                Text(picked > 0 && !selected ? "\(picked.formatted())/\(total.formatted())" : total.formatted())
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(PrismediaColor.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .layoutPriority(1)
                    .accessibilityHidden(true)
            }
            Spacer(minLength: 0)
            Button {
                toggleDay(day)
            } label: {
                Image(systemName: symbol)
                    .font(.title3)
                    .foregroundStyle(picked > 0 ? PrismediaColor.textPrimary : PrismediaColor.textSecondary)
                    .frame(minWidth: PrismediaLayout.minimumHitTarget, minHeight: layout.options.headingHeight)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(selected ? Text("Deselect \(date)") : Text("Select \(date)"))
            .accessibilityValue("\(picked) of \(total) selected")
            .accessibilityAddTraits(selected ? .isSelected : [])
            .accessibilityIdentifier("photos.select-day.\(day.date?.wireValue ?? "undated")")
        }
        .padding(.leading, headingInset)
        .padding(.trailing, headingInset > 0 ? PrismediaSpacing.extraSmall : 0)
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
