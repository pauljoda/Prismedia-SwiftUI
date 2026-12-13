import SwiftUI

/// The folders inside a library or one of its folders.
struct PhotoBackupFolderList: View {
    @State private var folders = AdministrativeCollectionLoadState<PhotoBackupFolder>()
    let library: PhotoBackupLibrary
    /// `nil` lists the library's top level.
    let folder: PhotoBackupFolder?
    let service: any PhotoBackupServicing
    let choose: (PhotoBackupFolder) -> Void

    var body: some View {
        List {
            if let folder {
                Section {
                    PrismediaButton("Use This Folder", systemImage: "folder", form: .fill) { choose(folder) }
                }
            }
            Section {
                if let error = folders.errorMessage {
                    PrismediaRetryView(
                        title: "Couldn't Load Folders", message: error,
                        isRetrying: folders.isLoading, retry: { Task { await load() } })
                } else if folders.isLoading && folders.items.isEmpty {
                    ProgressView("Loading folders…").frame(maxWidth: .infinity)
                } else if folders.items.isEmpty && folder == nil {
                    Text("No folders").foregroundStyle(PrismediaColor.textSecondary)
                }
                ForEach(folders.items) { folder in
                    NavigationLink(value: folder) {
                        Label(folder.name, systemImage: "folder")
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .prismediaScreenBackground()
        .navigationTitle(folder?.name ?? library.label)
        .task { await load() }
    }

    private func load() async {
        let request = folders.begin()
        do {
            let loaded = try await service.folders(in: library, path: folder?.path ?? "")
            folders.succeed(loaded, request: request, isCancelled: Task.isCancelled)
        } catch {
            folders.fail(error, request: request, isCancelled: Task.isCancelled)
        }
    }
}

#if DEBUG
    #Preview("Photo Backup Folders") {
        PreviewShell {
            NavigationStack {
                if let service = PhotoBackupPreviewData.session().service {
                    PhotoBackupFolderList(
                        library: PhotoBackupPreviewData.library, folder: PhotoBackupPreviewData.folder,
                        service: service, choose: { _ in })
                }
            }
        }
    }
#endif
