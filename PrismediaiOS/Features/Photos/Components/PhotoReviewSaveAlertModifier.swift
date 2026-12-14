import SwiftUI

/// Says why a change made in a review could not be saved.
private struct PhotoReviewSaveAlertModifier: ViewModifier {
    let history: PhotoReviewHistory

    func body(content: Content) -> some View {
        content.alert("Couldn’t Save", isPresented: isPresented) {
        } message: {
            Text(history.errorMessage ?? "")
        }
    }

    private var isPresented: Binding<Bool> {
        Binding {
            history.errorMessage != nil
        } set: {
            if !$0 { history.dismissError() }
        }
    }
}

extension View {
    func saveAlert(for history: PhotoReviewHistory) -> some View {
        modifier(PhotoReviewSaveAlertModifier(history: history))
    }
}

#if DEBUG && os(iOS)
    #Preview("Photo Review Save Error") {
        @Previewable @State var history = PhotoReviewHistory()
        PhotosPreview { _ in
            Color.clear
                .saveAlert(for: history)
                .task { await history.attempt { throw URLError(.cannotConnectToHost) } }
        }
    }
#endif
