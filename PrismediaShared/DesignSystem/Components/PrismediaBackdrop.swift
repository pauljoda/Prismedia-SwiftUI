import SwiftUI

/// The dark room beneath system navigation and Liquid Glass. On Apple TV, a page that belongs to
/// one kind of media opens with that kind's folded paper, which moves away with the content.
/// iPhone and iPad stay plain, because the paper would crowd their navigation and search bars.
public struct PrismediaBackdrop: View {
    #if os(tvOS)
        @Environment(\.prismediaPaper) private var paper
        private let scrolled: CGFloat

        /// - Parameter scrolled: How far the page's content has moved up.
        public init(scrolled: CGFloat = 0) {
            self.scrolled = scrolled
        }
    #else
        public init() {}
    #endif

    public var body: some View {
        PrismediaColor.room
            #if os(tvOS)
                .overlay(alignment: .top) {
                    if paper.name != nil {
                        PrismediaPaperFan(paper: paper, pivot: PrismediaLayout.paperHeaderPivot)
                            .frame(height: PrismediaLayout.paperHeaderHeight)
                            .compositingGroup()
                            .shadow(color: .black.opacity(0.5), radius: 10, y: 4)
                            .offset(y: min(0, -scrolled))
                    }
                }
            #endif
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
