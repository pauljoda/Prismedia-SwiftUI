import SwiftUI

/// Lays a full-page generic surface on the shared room.
public struct PrismediaScreenBackgroundModifier: ViewModifier {
    #if os(tvOS)
        @Environment(\.prismediaPaper) private var paper
        @State private var scrolled: CGFloat = 0
    #endif

    public init() {}

    public func body(content: Content) -> some View {
        #if os(iOS)
            content
                .scrollContentBackground(.hidden)
                .containerBackground(for: .navigation) { PrismediaBackdrop() }
                .background { PrismediaBackdrop() }
        #elseif os(tvOS)
            // Only a page with folded paper needs to know where its content is, and only until the
            // paper has left the screen.
            content
                .onScrollGeometryChange(for: CGFloat.self) { geometry in
                    guard paper.name != nil else { return 0 }
                    let offset = geometry.contentOffset.y + geometry.contentInsets.top
                    return min(max(offset, 0), PrismediaLayout.paperHeaderHeight * 1.2)
                } action: { _, offset in
                    scrolled = offset
                }
                .background { PrismediaBackdrop(scrolled: scrolled) }
        #else
            content
                .scrollContentBackground(.hidden)
                .background { PrismediaBackdrop() }
        #endif
    }
}

extension View {
    public func prismediaScreenBackground() -> some View {
        modifier(PrismediaScreenBackgroundModifier())
    }
}

#if DEBUG
    #Preview("Screen Background") {
        NavigationStack {
            List {
                Label("Movies", systemImage: "movieclapper")
                Text("System navigation stays above the room.")
            }
            .navigationTitle("Movies")
            .prismediaScreenBackground()
        }
        .environment(\.prismediaPaper, .coral)
        .preferredColorScheme(.dark)
    }
#endif
