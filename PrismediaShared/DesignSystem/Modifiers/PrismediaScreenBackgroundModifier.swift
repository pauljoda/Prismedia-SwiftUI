import SwiftUI

/// Lays a full-page generic surface on the shared room.
public struct PrismediaScreenBackgroundModifier: ViewModifier {
    @Environment(\.prismediaPaper) private var paper
    @State private var scrolled: CGFloat = 0

    public init() {}

    public func body(content: Content) -> some View {
        #if os(iOS)
            following(content)
                .scrollContentBackground(.hidden)
                .containerBackground(for: .navigation) { backdrop }
                .background { backdrop }
        #elseif os(tvOS)
            following(content)
                .background { backdrop }
        #else
            following(content)
                .scrollContentBackground(.hidden)
                .background { backdrop }
        #endif
    }

    private var backdrop: some View {
        PrismediaBackdrop(scrolled: scrolled)
            .environment(\.prismediaPaper, paper)
    }

    /// Only a page with folded paper needs to know where its content is, and only until the paper
    /// has left the screen.
    private func following(_ content: Content) -> some View {
        content.onScrollGeometryChange(for: CGFloat.self) { geometry in
            guard paper.name != nil else { return 0 }
            let offset = geometry.contentOffset.y + geometry.contentInsets.top
            return min(max(offset, 0), PrismediaLayout.paperHeaderHeight * 1.2)
        } action: { _, offset in
            scrolled = offset
        }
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
                Text("The paper leaves with the content.")
            }
            .navigationTitle("Movies")
            .prismediaScreenBackground()
        }
        .environment(\.prismediaPaper, .coral)
        .preferredColorScheme(.dark)
    }
#endif
