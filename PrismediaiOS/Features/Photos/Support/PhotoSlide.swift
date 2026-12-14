import CoreGraphics
import Foundation

/// Picks photos while a finger slides over them, and scrolls the page when the finger comes near its top or
/// bottom.
@MainActor
final class PhotoSlide {
    /// Height of the part at the top and bottom in which the page scrolls.
    private static let edge: CGFloat = 90
    /// Points per frame when the finger is at the very edge.
    private static let topSpeed: CGFloat = 18

    private var start: Int?
    /// Whether the slide picks photos rather than letting go of them.
    private var picks = true
    /// Where the finger is, from the top left of the visible part of the page.
    private var finger = CGPoint.zero
    private var scrolling: Task<Void, Never>?

    func begin(at point: CGPoint, grid: PhotoGrid, store: PhotoTimelineStore, selection: PhotoSelection) {
        guard let position = grid.days.photo(at: point), let photo = store.photo(at: position) else { return }
        start = position
        picks = !selection.contains(photo.id)
        selection.beginSlide()
        move(to: point, grid: grid, store: store, selection: selection) { _ in }
    }

    /// - Parameter scroll: Moves the page to a distance from the start of the photos.
    func move(
        to point: CGPoint, grid: PhotoGrid, store: PhotoTimelineStore, selection: PhotoSelection,
        scroll: @escaping (CGFloat) -> Void
    ) {
        guard start != nil else { return }
        finger = CGPoint(x: point.x, y: point.y - grid.offset)
        pick(grid: grid, store: store, selection: selection)
        guard scrolling == nil, speed(in: grid) != 0 else { return }
        scrolling = Task { [weak self] in
            while let self, !Task.isCancelled {
                let speed = self.speed(in: grid)
                guard speed != 0 else { break }
                scroll(min(max(0, grid.offset + speed), max(0, grid.height - grid.viewport)))
                self.pick(grid: grid, store: store, selection: selection)
                try? await Task.sleep(for: .milliseconds(16))
            }
            self?.scrolling = nil
        }
    }

    func end(selection: PhotoSelection) {
        scrolling?.cancel()
        scrolling = nil
        start = nil
        selection.endSlide()
    }

    private func pick(grid: PhotoGrid, store: PhotoTimelineStore, selection: PhotoSelection) {
        // Between two photos, what was picked so far stays.
        guard let start, let position = grid.days.photo(at: CGPoint(x: finger.x, y: finger.y + grid.offset))
        else { return }
        selection.slide(picks, over: store.photos(in: min(start, position)...max(start, position)))
    }

    private func speed(in grid: PhotoGrid) -> CGFloat {
        let above = Self.edge - finger.y
        let below = finger.y - (grid.viewport - Self.edge)
        if above > 0, grid.offset > 0 { return -min(1, above / Self.edge) * Self.topSpeed }
        if below > 0, grid.offset + grid.viewport < grid.height { return min(1, below / Self.edge) * Self.topSpeed }
        return 0
    }
}
