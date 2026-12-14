#if os(iOS)
    import SwiftUI

    /// Asks what a ``PhotoAlbumAction`` still needs to know and carries it out.
    struct PhotoAlbumActionsModifier: ViewModifier {
        @Environment(PhotosPresenter.self) private var presenter
        @State private var album: PhotoAlbum?
        @State private var isNaming = false
        @State private var confirmsDeletion = false
        @State private var errorMessage: String?
        @Binding var action: PhotoAlbumAction?
        let service: any PhotosServicing
        /// Called after the album changed, with whether it is gone.
        let onFinish: (Bool) -> Void

        func body(content: Content) -> some View {
            content
                .onChange(of: action != nil) { start() }
                .photoAlbumName("Rename Album", suggestion: album?.title ?? "", isPresented: $isNaming) { name in
                    guard let album else { return }
                    try await service.renameAlbum(album, to: name)
                    onFinish(false)
                }
                .alert("Delete “\(album?.title ?? "")”?", isPresented: $confirmsDeletion) {
                    Button("Cancel", role: .cancel) {}
                    Button("Delete Album", role: .destructive, action: delete)
                } message: {
                    Text("The photos in it stay in your library.")
                }
                .alert(
                    "Couldn’t Delete Album",
                    isPresented: Binding {
                        errorMessage != nil
                    } set: {
                        if !$0 { errorMessage = nil }
                    }
                ) {
                } message: {
                    Text(errorMessage ?? "")
                }
        }

        private func start() {
            guard let action else { return }
            self.action = nil
            switch action {
            case .rename(let album):
                self.album = album
                isNaming = true
            case .editRules(let album):
                presenter.showSheet(PhotoAlbumRulesSheet(albumID: album.id, service: service) { _ in onFinish(false) })
            case .delete(let album):
                self.album = album
                confirmsDeletion = true
            }
        }

        private func delete() {
            guard let album else { return }
            Task {
                do {
                    try await service.deleteAlbum(album.id)
                    onFinish(true)
                } catch {
                    errorMessage = error.localizedDescription
                }
            }
        }
    }

    extension View {
        /// Carries out what ``action`` is set to.
        func photoAlbumActions(
            _ action: Binding<PhotoAlbumAction?>, service: any PhotosServicing,
            onFinish: @escaping (_ isDeleted: Bool) -> Void
        ) -> some View {
            modifier(PhotoAlbumActionsModifier(action: action, service: service, onFinish: onFinish))
        }
    }
#endif
