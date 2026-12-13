import SwiftUI

/// Browses a library's folders and picks one.
struct PhotoBackupFolderPicker: View {
    @Environment(\.dismiss) private var dismiss
    let library: PhotoBackupLibrary
    let service: any PhotoBackupServicing
    let choose: (PhotoBackupFolder) -> Void

    var body: some View {
        NavigationStack {
            PhotoBackupFolderList(library: library, folder: nil, service: service, choose: use)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        PrismediaToolbarActionButton("Cancel", systemImage: "xmark") { dismiss() }
                    }
                }
                .navigationDestination(for: PhotoBackupFolder.self) { folder in
                    PhotoBackupFolderList(library: library, folder: folder, service: service, choose: use)
                }
        }
    }

    private func use(_ folder: PhotoBackupFolder) {
        choose(folder)
        dismiss()
    }
}

#if DEBUG
    #Preview("Photo Backup Folder Picker") {
        PreviewShell {
            if let service = PhotoBackupPreviewData.session().service {
                PhotoBackupFolderPicker(library: PhotoBackupPreviewData.library, service: service) { _ in }
            }
        }
    }
#endif
