import SwiftUI

/// One month, with a photo on every day that has any.
struct PhotoMonthCalendar: View {
    let block: PhotoMonthBlock
    let options: PhotoMonthsLayout.Options
    let store: PhotoTimelineStore
    let open: (LocalDay) -> Void

    var body: some View {
        let days = Dictionary(block.month.days.map { ($0.date?.day ?? 0, $0) }) { first, _ in first }
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: PrismediaSpacing.small) {
                HStack(alignment: .firstTextBaseline, spacing: PrismediaSpacing.small) {
                    ViewThatFits(in: .horizontal) {
                        Text(PhotoDateText.month(block.month.month))
                        Text(PhotoDateText.month(block.month.month, isShort: true))
                            .minimumScaleFactor(0.65)
                    }
                    .font(.headline)
                    .lineLimit(1)
                    .accessibilityLabel(PhotoDateText.month(block.month.month))
                    Text(block.month.count, format: .number)
                        .font(.footnote.monospacedDigit())
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)
                        .layoutPriority(1)
                        .foregroundStyle(PrismediaColor.textSecondary)
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                HStack(spacing: options.cellGap) {
                    ForEach(Array(weekdays.enumerated()), id: \.offset) { _, name in
                        Text(name).lineLimit(1).minimumScaleFactor(0.5).frame(width: block.cell)
                    }
                }
                .font(.caption2)
                .foregroundStyle(PrismediaColor.textMuted)
                .accessibilityHidden(true)
            }
            .frame(height: options.headingHeight, alignment: .center)

            ZStack(alignment: .topLeading) {
                ForEach(1...block.month.month.length, id: \.self) { number in
                    let place = block.leading + number - 1
                    day(number, photos: days[number])
                        .offset(
                            x: CGFloat(place % 7) * (block.cell + options.cellGap),
                            y: CGFloat(place / 7) * (block.cell + options.cellGap))
                }
            }
        }
        .frame(width: block.width, height: block.height, alignment: .topLeading)
    }

    @ViewBuilder
    private func day(_ number: Int, photos day: PhotoDay?) -> some View {
        let size = CGSize(width: block.cell, height: block.cell)
        if let day, let date = day.date {
            Button {
                open(date)
            } label: {
                PhotoThumbnailImage(photo: store.cover(for: date), size: size)
                    .overlay(alignment: .top) {
                        LinearGradient(colors: [.black.opacity(0.55), .clear], startPoint: .top, endPoint: .bottom)
                            .frame(height: block.cell * 0.6)
                    }
                    .overlay(alignment: .topLeading) { label(number).foregroundStyle(PrismediaColor.onMedia) }
                    .clipShape(.rect(cornerRadius: PrismediaRadius.badge))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(PhotoDateText.day(date))
            .accessibilityValue("\(day.shapes.count) photos")
        } else {
            label(number)
                .foregroundStyle(PrismediaColor.textMuted)
                .frame(width: size.width, height: size.height, alignment: .topLeading)
                .overlay {
                    RoundedRectangle(cornerRadius: PrismediaRadius.badge)
                        .strokeBorder(PrismediaColor.borderSubtle, lineWidth: 0.5)
                }
                .accessibilityHidden(true)
        }
    }

    private func label(_ number: Int) -> some View {
        Text(number, format: .number)
            .font(.caption2.monospacedDigit().weight(.medium))
            .lineLimit(1)
            .minimumScaleFactor(0.35)
            .padding(min(PrismediaSpacing.extraSmall, block.cell / 10))
            .frame(width: block.cell, height: block.cell, alignment: .topLeading)
    }

    /// Short weekday names, starting with the first day of the week where the person is.
    private var weekdays: [String] {
        let names = Calendar.current.veryShortWeekdaySymbols
        let first = options.firstWeekday - 1
        return Array(names[first...] + names[..<first])
    }
}
