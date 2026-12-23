import Foundation
import SwiftUI

public struct PrismediaLoadingMark: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var startDate = Date()

    private static let frameInterval: TimeInterval = 1 / 60

    private let fixedFrame: PrismediaLoadingAnimationFrame?
    private let launchBrandNamespace: Namespace.ID?

    public init() {
        fixedFrame = nil
        launchBrandNamespace = nil
    }

    init(launchBrandNamespace: Namespace.ID?) {
        fixedFrame = nil
        self.launchBrandNamespace = launchBrandNamespace
    }

    init(previewProgress: Double) {
        fixedFrame = PrismediaLoadingAnimationFrame(progress: previewProgress)
        launchBrandNamespace = nil
    }

    init(previewFrame: PrismediaLoadingAnimationFrame) {
        fixedFrame = previewFrame
        launchBrandNamespace = nil
    }

    public var body: some View {
        content
            .frame(maxWidth: .infinity)
            .frame(height: PrismediaLayout.loadingAnimationHeight)
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var content: some View {
        if let fixedFrame {
            canvas(for: fixedFrame)
        } else {
            TimelineView(
                .animation(
                    minimumInterval: Self.frameInterval,
                    paused: reduceMotion
                )
            ) { context in
                canvas(
                    for: reduceMotion
                        ? .reducedMotion
                        : PrismediaLoadingAnimationFrame(
                            elapsedTime: context.date.timeIntervalSince(startDate)
                        )
                )
            }
        }
    }

    @ViewBuilder
    private func canvas(for frame: PrismediaLoadingAnimationFrame) -> some View {
        let mark = PrismediaMark(openness: frame.openness)
            .frame(width: PrismediaLayout.loadingPrismMark, height: PrismediaLayout.loadingPrismMark)
        if let launchBrandNamespace {
            mark.matchedGeometryEffect(id: "prismedia.launch.brand", in: launchBrandNamespace, isSource: true)
        } else {
            mark
        }
    }
}

#if DEBUG
    #Preview("Loading Mark · Opening") {
        ZStack {
            PrismediaBackdrop()
            PrismediaLoadingMark(previewProgress: 0.2)
        }
        .frame(
            width: PrismediaLayout.readableContentWidth / 2,
            height: PrismediaLayout.loadingAnimationHeight
        )
        .preferredColorScheme(.dark)
    }

    #Preview("Loading Mark · Open") {
        ZStack {
            PrismediaBackdrop()
            PrismediaLoadingMark(previewProgress: 0.44)
        }
        .frame(
            width: PrismediaLayout.readableContentWidth,
            height: PrismediaLayout.loadingAnimationHeight
        )
        .preferredColorScheme(.dark)
    }

    #Preview("Loading Mark · Reduce Motion") {
        ZStack {
            PrismediaBackdrop()
            PrismediaLoadingMark(previewFrame: .reducedMotion)
        }
        .frame(
            width: PrismediaLayout.readableContentWidth / 2,
            height: PrismediaLayout.loadingAnimationHeight
        )
        .preferredColorScheme(.dark)
    }
#endif
