import QuartzCore

/// A display link keeps its target alive, so it holds this instead of the renderer.
@MainActor
final class VideoRefreshTarget: NSObject {
    private let action: (CADisplayLink) -> Void

    init(action: @escaping (CADisplayLink) -> Void) { self.action = action }

    @objc func refreshed(_ link: CADisplayLink) { action(link) }
}
