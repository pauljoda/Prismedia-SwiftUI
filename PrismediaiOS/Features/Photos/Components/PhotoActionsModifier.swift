#if os(iOS)
    import SwiftUI

    /// Asks what a ``PhotoAction`` still needs to know, carries it out, and tells what came of it.
    struct PhotoActionsModifier: ViewModifier {
        @Environment(PhotosPresenter.self) private var presenter
        @State private var doomed: [EntityThumbnail] = []
        @State private var confirmsDeletion = false
        @State private var deletion = PhotoDeletion()
        @State private var reportsFailure = false
        @Binding var action: PhotoAction?
        let photos: PhotosDependencies
        let onFinish: (PhotoActionResult) -> Void

        func body(content: Content) -> some View {
            content
                .onChange(of: action != nil) { start() }
                .alert(
                    doomed.count == 1 ? "Delete This Photo?" : "Delete \(doomed.count) Photos?",
                    isPresented: $confirmsDeletion
                ) {
                    Button("Cancel", role: .cancel) {}
                    Button("Delete", role: .destructive) { delete(doomed) }
                } message: {
                    Text(
                        doomed.count == 1
                            ? "Its file is deleted from the server. This cannot be undone."
                            : "Their files are deleted from the server. This cannot be undone.")
                }
                .alert("Couldn’t Delete \(deletion.failed.count) Photos", isPresented: $reportsFailure) {
                    Button("OK", role: .cancel) {}
                    Button("Try Again") { delete(deletion.failed) }
                } message: {
                    Text(deletion.errorMessage ?? "")
                }
                .overlay(alignment: .bottom) {
                    if deletion.isRunning, deletion.total > 1 { PhotoDeletionCard(deletion: deletion) }
                }
        }

        private func start() {
            guard let action else { return }
            self.action = nil
            switch action {
            case .edit(let selected):
                presenter.showSheet(PhotoEditSheet(selected, photos: photos) { onFinish(.edited($0)) })
            case .addToAlbum(let selected):
                presenter.showSheet(
                    PhotoAlbumPicker(selected: selected, service: photos.service) { onFinish(.addedToAlbum) })
            case .delete(let selected):
                doomed = selected
                confirmsDeletion = !selected.isEmpty
            }
        }

        private func delete(_ doomed: [EntityThumbnail]) {
            Task {
                let deleted = await deletion.delete(doomed, with: photos.service)
                if !deleted.isEmpty { onFinish(.deleted(deleted.map(\.id))) }
                reportsFailure = !deletion.failed.isEmpty
            }
        }
    }

    extension View {
        /// Carries out what ``action`` is set to.
        func photoActions(
            _ action: Binding<PhotoAction?>, photos: PhotosDependencies,
            onFinish: @escaping (PhotoActionResult) -> Void
        ) -> some View {
            modifier(PhotoActionsModifier(action: action, photos: photos, onFinish: onFinish))
        }
    }
#endif
