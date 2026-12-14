import SwiftUI

/// Counts the view it is applied to as one that shows a Photos page.
private struct PhotosPageModifier: ViewModifier {
    @State private var presence: PhotosContinuity.Presence

    init(page: AnyHashable, state: AnyObject, continuity: PhotosContinuity) {
        _presence = State(
            initialValue: PhotosContinuity.Presence(page: page, state: state, continuity: continuity))
    }

    func body(content: Content) -> some View { content }
}

extension View {
    /// Keeps the state of a Photos page while folding or unfolding an iPhone.
    func carried(_ state: AnyObject, as page: some Hashable, in photos: PhotosDependencies) -> some View {
        modifier(PhotosPageModifier(page: AnyHashable(page), state: state, continuity: photos.continuity))
    }
}
