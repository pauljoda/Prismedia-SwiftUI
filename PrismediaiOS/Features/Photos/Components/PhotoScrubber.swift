import SwiftUI

/// A handle along the edge that moves through the whole timeline and names the month it is at. Wide pages
/// also show where each year starts.
struct PhotoScrubber: View {
    @State private var isDragging = false
    @State private var grab: CGFloat = 0
    @State private var isShown = false
    let grid: PhotoGrid
    let isScrolling: Bool
    let showsYears: Bool
    let scroll: (CGFloat) -> Void

    private static let space = "photo-scrubber"
    private static let handleHeight: CGFloat = 48

    var body: some View {
        GeometryReader { geometry in
            let travel = max(1, geometry.size.height - Self.handleHeight)
            let length = max(1, grid.height - grid.viewport)
            let top = min(1, max(0, grid.offset / length)) * travel
            ZStack(alignment: .topTrailing) {
                if showsYears { years(travel: travel, length: length) }
                handle
                    .offset(y: top)
                    .gesture(drag(top: top, travel: travel, length: length))
                    .opacity(showsYears || isShown ? 1 : 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
        }
        .coordinateSpace(.named(Self.space))
        .sensoryFeedback(.selection, trigger: isDragging ? mark?.month : nil)
        .task(id: isScrolling || isDragging) {
            if isScrolling || isDragging {
                withAnimation(.easeOut(duration: 0.15)) { isShown = true }
            } else {
                try? await Task.sleep(for: .seconds(1.2))
                guard !Task.isCancelled else { return }
                withAnimation(.easeOut(duration: 0.3)) { isShown = false }
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Date")
        .accessibilityValue(PhotoDateText.month(mark?.month))
        .accessibilityAdjustableAction(moveMonth)
    }

    private var mark: PhotoMark? { grid.mark(at: grid.offset) }

    private var handle: some View {
        HStack(spacing: PrismediaSpacing.small) {
            if isDragging {
                Text(PhotoDateText.month(mark?.month))
                    .font(.headline)
                    .padding(.horizontal, PrismediaSpacing.medium)
                    .padding(.vertical, PrismediaSpacing.small)
                    .glassEffect(.regular, in: .capsule)
                    .fixedSize()
                    .transition(.opacity)
            }
            Image(systemName: "chevron.up.chevron.down")
                .font(.footnote.weight(.semibold))
                .frame(width: 30, height: Self.handleHeight)
                .glassEffect(.regular.interactive(), in: .capsule)
                .padding(.trailing, PrismediaSpacing.extraSmall)
                .padding(.leading, PrismediaSpacing.small)
                .contentShape(.rect)
        }
        .animation(.easeOut(duration: 0.15), value: isDragging)
    }

    private func drag(top: CGFloat, travel: CGFloat, length: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named(Self.space))
            .onChanged { value in
                if !isDragging {
                    isDragging = true
                    grab = value.startLocation.y - top
                }
                scroll(min(1, max(0, (value.location.y - grab) / travel)) * length)
            }
            .onEnded { _ in isDragging = false }
    }

    /// Year names where each year starts, leaving out those that would overlap the one above.
    private func years(travel: CGFloat, length: CGFloat) -> some View {
        var labels: [(year: Int, top: CGFloat)] = []
        for mark in grid.marks {
            guard let year = mark.month?.year, year != labels.last?.year else { continue }
            let top = min(1, mark.top / length) * travel + Self.handleHeight / 2
            if let last = labels.last, top - last.top < 22 { continue }
            labels.append((year, top))
        }
        return ForEach(labels, id: \.year) { label in
            Text(verbatim: String(label.year))
                .font(.caption2.monospacedDigit())
                .foregroundStyle(PrismediaColor.textSecondary)
                .frame(width: 40, height: 20)
                .offset(y: label.top - 10)
        }
    }

    private func moveMonth(_ direction: AccessibilityAdjustmentDirection) {
        guard let mark else { return }
        // Months with few photos may start side by side.
        let next =
            direction == .increment
            ? grid.marks.first { $0.top > mark.top } : grid.marks.last { $0.top < mark.top }
        if let next { scroll(next.top) }
    }
}
