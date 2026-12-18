#if os(iOS)
    import SwiftUI

    /// Shows at a glance whether this device's photos are backed up, and opens the backup's settings.
    struct PhotoBackupButton: View {
        @Environment(PhotoBackupSession.self) private var backup
        @Environment(PhotosPresenter.self) private var presenter

        var body: some View {
            Button(action: presenter.openPhotoBackup) {
                Label("Photo Backup", systemImage: status.systemImage)
                    .symbolEffect(.pulse, isActive: status == .running)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(status == .attention ? PrismediaColor.warning : PrismediaColor.textPrimary)
            }
            .accessibilityValue(status.detail(for: backup))
            .accessibilityIdentifier("photos.backup")
            .task { await backup.refreshProgress() }
        }

        private var status: PhotoBackupStatus { PhotoBackupStatus(backup) }
    }

    extension PhotosPresenter {
        func openPhotoBackup() {
            showSheet(
                NavigationStack {
                    PhotoBackupSettingsView()
                        .prismediaInlineNavigationTitle()
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                PrismediaToolbarActionButton(
                                    "Done", systemImage: "checkmark", action: closeSheet)
                            }
                        }
                })
        }
    }

    #if DEBUG
        #Preview("Photo Backup Button") {
            PreviewShell {
                NavigationStack {
                    Color.black.toolbar { PhotoBackupButton() }
                }
                .environment(PhotoBackupPreviewData.session())
                .photosPresentations()
            }
        }
    #endif
#endif
