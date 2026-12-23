import SwiftUI

/// Makes sure a search field in the navigation bar is on screen when its page opens.
///
/// A split view keeps one navigation bar for its detail column. When the page before had no
/// search field, the bar doesn't make room for the first one that arrives, and the field stays
/// missing until another page opens. Showing the bar just after the page arrives lays it out
/// again with the field.
struct TopSearchFieldLayoutModifier: ViewModifier {
    #if os(iOS)
        @Environment(\.horizontalSizeClass) private var horizontalSizeClass
        @State private var showsBar = false
    #endif

    func body(content: Content) -> some View {
        #if os(iOS)
            content
                .toolbarVisibility(
                    showsBar || horizontalSizeClass == .compact ? .automatic : .hidden, for: .navigationBar
                )
                .task {
                    try? await Task.sleep(for: .milliseconds(10))
                    showsBar = true
                }
        #else
            content
        #endif
    }
}

extension View {
    /// Keeps this page's navigation bar search field from going missing the first time the page opens.
    func laysOutTopSearchField() -> some View {
        modifier(TopSearchFieldLayoutModifier())
    }
}
