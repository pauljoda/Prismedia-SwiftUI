import Foundation

/// One moment of the loading mark: the prism's slices open in turn, rest, then fold away in turn.
struct PrismediaLoadingAnimationFrame: Equatable, Sendable {
    static let cycleDuration: TimeInterval = 2.6
    static let reducedMotion = PrismediaLoadingAnimationFrame(openness: [])

    private static let sliceCount = 4
    private static let stagger = 0.07
    private static let foldDuration = 0.24
    private static let closingStart = 0.55

    /// How far each slice has opened, front slice first. Empty means the whole mark.
    let openness: [Double]

    init(elapsedTime: TimeInterval) {
        let wrapped = elapsedTime.truncatingRemainder(dividingBy: Self.cycleDuration)
        self.init(progress: (wrapped < 0 ? wrapped + Self.cycleDuration : wrapped) / Self.cycleDuration)
    }

    init(progress: Double) {
        self.init(
            openness: (0..<Self.sliceCount).map { index in
                // The back slice leads, so a slice never opens behind one that is already in front of it.
                let delay = Double(Self.sliceCount - 1 - index) * Self.stagger
                let opened = Self.smoothstep(progress, from: delay, to: delay + Self.foldDuration)
                let closing = Self.closingStart + Double(index) * Self.stagger
                let closed = Self.smoothstep(progress, from: closing, to: closing + Self.foldDuration)
                return opened * (1 - closed)
            }
        )
    }

    private init(openness: [Double]) {
        self.openness = openness
    }

    private static func smoothstep(_ value: Double, from start: Double, to end: Double) -> Double {
        let progress = min(max((value - start) / (end - start), 0), 1)
        return progress * progress * (3 - (2 * progress))
    }
}
