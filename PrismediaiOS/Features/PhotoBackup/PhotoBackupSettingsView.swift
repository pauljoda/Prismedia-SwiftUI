#if os(iOS)
    import SwiftUI

    /// Backs up this device's photos to a library folder, or sets that up.
    struct PhotoBackupSettingsView: View {
        @Environment(PhotoBackupSession.self) private var backup

        var body: some View {
            Group {
                if let configuration = backup.configuration {
                    Form {
                        PhotoBackupStatusSection(backup: backup)
                        Section("Backup Folder") {
                            LabeledContent("Library", value: configuration.destination.library.label)
                            LabeledContent("Folder", value: configuration.destination.folder.path)
                        }
                        PhotoBackupOptionsSection(
                            includesVideos: option(\.includesVideos),
                            includesLivePhotoVideos: option(\.includesLivePhotoVideos),
                            allowsCellular: option(\.allowsCellular)
                        )
                        PhotoBackupTurnOffSection { backup.turnOff() }
                    }
                } else if let service = backup.service {
                    PhotoBackupSetupForm(service: service, backup: backup)
                } else {
                    ContentUnavailableView("Backup Unavailable", systemImage: "lock",
                        description: Text("Sign in with an account that can create libraries."))
                }
            }
            .id(backup.account?.storageKey)
            .prismediaScreenBackground()
            .navigationTitle("Photo Backup")
            .task(id: backup.configuration) { await backup.refreshProgress() }
            .accessibilityIdentifier("photo-backup.settings")
        }

        private func option(_ keyPath: WritableKeyPath<PhotoBackupConfiguration, Bool>) -> Binding<Bool> {
            Binding(
                get: { backup.configuration?[keyPath: keyPath] ?? false },
                set: { value in backup.update { $0[keyPath: keyPath] = value } }
            )
        }
    }

    #if DEBUG
        #Preview("Photo Backup · Setup") {
            PreviewShell {
                NavigationStack { PhotoBackupSettingsView() }
                    .environment(PhotoBackupPreviewData.session())
            }
        }

        #Preview("Photo Backup · On") {
            @Previewable @State var backup = PhotoBackupPreviewData.session()
            PreviewShell {
                NavigationStack { PhotoBackupSettingsView() }
                    .environment(backup)
                    .task {
                        await backup.turnOn(
                            PhotoBackupConfiguration(
                                destination: PhotoBackupDestination(
                                    library: PhotoBackupPreviewData.library,
                                    folder: PhotoBackupPreviewData.folder)),
                            isNewFolder: true)
                    }
            }
        }
    #endif
#endif
