import SwiftUI

/// The name of a day above its photos, with a button that selects all of them.
struct PhotoDayHeading: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let day: PhotoDay
    let height: CGFloat
    /// Keeps the heading away from the edges of a screen that the photos fill.
    let inset: CGFloat
    let selection: PhotoSelection
    let toggle: (PhotoDay) -> Void

    var body: some View {
        let total = day.shapes.count
        let picked = selection.count(on: day)
        let selected = picked == total
        let date = PhotoDateText.day(day.date)
        let symbol = selected ? "checkmark.circle.fill" : (picked > 0 ? "minus.circle.fill" : "checkmark.circle")
        HStack(spacing: PrismediaSpacing.small) {
            textLayout {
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
                toggle(day)
            } label: {
                Image(systemName: symbol)
                    .font(.title3)
                    .foregroundStyle(picked > 0 ? PrismediaColor.textPrimary : PrismediaColor.textSecondary)
                    .frame(minWidth: PrismediaLayout.minimumHitTarget, minHeight: height)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(selected ? Text("Deselect \(date)") : Text("Select \(date)"))
            .accessibilityValue("\(picked) of \(total) selected")
            .accessibilityAddTraits(selected ? .isSelected : [])
            .accessibilityIdentifier("photos.select-day.\(day.date?.wireValue ?? "undated")")
        }
        .padding(.leading, inset)
        .padding(.trailing, inset > 0 ? PrismediaSpacing.extraSmall : 0)
    }

    private var textLayout: AnyLayout {
        if typeSize.isAccessibilitySize {
            AnyLayout(VStackLayout(alignment: .leading, spacing: PrismediaSpacing.extraExtraSmall))
        } else {
            AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: PrismediaSpacing.small))
        }
    }
}

/// Scrolling leaves headings that stay on the page alone. What is picked is observed.
extension PhotoDayHeading: Equatable {
    nonisolated static func == (left: Self, right: Self) -> Bool {
        left.day == right.day && left.height == right.height && left.inset == right.inset
            && left.selection === right.selection
    }
}
