import SwiftUI

/// The dark room beneath system navigation and Liquid Glass. A page that belongs to one kind of
/// media opens with that kind's folded paper, which moves away with the content.
public struct PrismediaBackdrop: View {
    @Environment(\.prismediaPaper) private var paper
    private let scrolled: CGFloat

    /// - Parameter scrolled: How far the page's content has moved up.
    public init(scrolled: CGFloat = 0) {
        self.scrolled = scrolled
    }

    public var body: some View {
        PrismediaColor.room
            .overlay(alignment: .top) {
                if paper.name != nil {
                    PrismediaPaperFan(paper: paper, pivot: PrismediaLayout.paperHeaderPivot)
                        .frame(height: PrismediaLayout.paperHeaderHeight)
                        .compositingGroup()
                        .shadow(color: .black.opacity(0.5), radius: 10, y: 4)
                        .offset(y: min(0, -scrolled))
                }
            }
            .clipped()
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

#if DEBUG
    #Preview("Backdrop") {
        PrismediaBackdrop().preferredColorScheme(.dark)
    }

    #Preview("Backdrop · Movies") {
        PrismediaBackdrop()
            .environment(\.prismediaPaper, .coral)
            .preferredColorScheme(.dark)
    }
#endif
