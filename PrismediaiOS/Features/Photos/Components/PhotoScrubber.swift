import SwiftUI

/// Moves through the whole timeline by month. Every month has the same share of the track, and its color shows
/// how many photos it has. The track stays the same however far the page is scrolled, so nothing shifts under
/// the finger. Phones show it while the page moves.
struct PhotoScrubber: View {
    /// A spot picked here. It can differ from the first month on screen: the photos move by whole months, and
    /// calendars share rows.
    private struct Pick {
        let position: CGFloat
        let offset: CGFloat
    }

    /// Resets by itself, also when the system takes the touch away.
    @GestureState private var isDragging = false
    /// Distance of the finger from the top of the handle.
    @State private var grab: CGFloat = 0
    @State private var isShown = false
    /// Holds until the page is scrolled some other way.
    @State private var picked: Pick?
    /// Height of the track while it is dragged, whatever the bars around it do meanwhile.
    @State private var heldHeight: CGFloat?
    let grid: PhotoGrid
    let isScrolling: Bool
    /// Whether there is room beside the photos, where the track is always shown.
    let isWide: Bool
    let scroll: (CGFloat) -> Void

    private static let space = "photo-scrubber"
    private static let handleHeight: CGFloat = 48
    /// Months with less of the track than this are moved to as a whole.
    private static let snapLength: CGFloat = 12

    var body: some View {
        GeometryReader { geometry in
            let height = heldHeight ?? geometry.size.height
            let length = max(1, height - Self.handleHeight)
            if grid.track.isScrollable {
                track(length: length)
                    .frame(width: geometry.size.width, height: height, alignment: .topTrailing)
            }
        }
        .coordinateSpace(.named(Self.space))
        .onChange(of: isDragging) { if !isDragging { heldHeight = nil } }
        .sensoryFeedback(.selection, trigger: isDragging ? month : nil)
        .task(id: isScrolling || isDragging) {
            if isScrolling || isDragging {
                withAnimation(.easeOut(duration: 0.15)) { isShown = true }
            } else {
                try? await Task.sleep(for: .seconds(2))
                guard !Task.isCancelled else { return }
                withAnimation(.easeOut(duration: 0.3)) { isShown = false }
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Date")
        .accessibilityValue(PhotoDateText.month(mark?.month))
        .accessibilityAdjustableAction(moveMonth)
    }

    private var position: CGFloat {
        if let picked, isDragging || abs(picked.offset - max(0, grid.offset)) < 2 { return picked.position }
        return grid.track.position(at: max(0, grid.offset))
    }

    private var month: Int? { grid.track.month(at: position) }
    private var mark: PhotoMark? { month.map { grid.marks[$0] } }

    private func track(length: CGFloat) -> some View {
        let top = position / CGFloat(grid.marks.count) * length
        return ZStack(alignment: .topTrailing) {
            Group {
                if !isWide, isDragging { shade.transition(.opacity) }
                Group {
                    if isWide || isDragging {
                        PhotoTrackYears(marks: grid.marks, length: length, covered: top - 30...top + 30)
                            .foregroundStyle(isWide ? PrismediaColor.textSecondary : PrismediaColor.onMedia)
                            .padding(.trailing, isWide ? 18 : 16)
                            .transition(.opacity)
                    }
                    PhotoHeatStrip(densities: grid.densities)
                        .frame(width: isWide ? 8 : 5, height: length)
                        .padding(.trailing, isWide ? 6 : 4)
                }
                .offset(y: Self.handleHeight / 2)
            }
            .allowsHitTesting(false)
            if isWide {
                Color.clear
                    .frame(width: 44)
                    .contentShape(.rect)
                    .gesture(drag(from: nil, length: length))
            }
            handle
                .offset(y: top)
                .gesture(drag(from: top, length: length))
        }
        .opacity(isWide || isShown ? 1 : 0)
        .animation(.easeOut(duration: 0.15), value: isDragging)
    }

    /// Darkens the photos behind the years.
    private var shade: some View {
        LinearGradient(colors: [.clear, .black.opacity(0.75)], startPoint: .leading, endPoint: .trailing)
            .frame(width: 96)
            .ignoresSafeArea()
    }

    private var handle: some View {
        HStack(spacing: PrismediaSpacing.small) {
            if isDragging, let mark {
                HStack(spacing: PrismediaSpacing.small) {
                    Text(PhotoDateText.month(mark.month))
                    Text(mark.count, format: .number).foregroundStyle(.secondary)
                }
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
                .glassEffect(.regular, in: .capsule)
                .padding(.trailing, PrismediaSpacing.extraSmall)
                .padding(.leading, PrismediaSpacing.small)
                .contentShape(.rect)
        }
    }

    /// - Parameter top: Where the handle is when it is grabbed, or nil to bring it to the finger.
    private func drag(from top: CGFloat?, length: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named(Self.space))
            .updating($isDragging) { _, isDragging, _ in isDragging = true }
            .onChanged { value in
                if heldHeight == nil {
                    heldHeight = length + Self.handleHeight
                    picked = nil
                    grab = top.map { value.startLocation.y - $0 } ?? Self.handleHeight / 2
                }
                pick((value.location.y - grab) / length * CGFloat(grid.marks.count), length: length)
            }
    }

    private func pick(_ position: CGFloat, length: CGFloat) {
        let count = CGFloat(grid.marks.count)
        let position = min(count, max(0, position))
        let isSnapping = length / count < Self.snapLength
        let offset = grid.track.offset(at: isSnapping && position < count ? position.rounded(.down) : position)
        let isMoving = picked?.offset != offset || !isDragging
        picked = Pick(position: position, offset: offset)
        if isMoving { scroll(offset) }
    }

    private func moveMonth(_ direction: AccessibilityAdjustmentDirection) {
        guard let month else { return }
        let next = direction == .increment ? month + 1 : month - 1
        if grid.marks.indices.contains(next) { pick(CGFloat(next), length: 1) }
    }
}
