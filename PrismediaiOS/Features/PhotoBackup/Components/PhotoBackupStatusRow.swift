#if os(iOS)
    import SwiftUI

    /// Account and Photos lead to the same device-specific backup.
    struct PhotoBackupStatusRow: View {
        @Environment(PhotoBackupSession.self) private var backup

        var body: some View {
            NavigationLink {
                PhotoBackupSettingsView()
            } label: {
                PhotoBackupSummary(backup: backup)
            }
            .accessibilityIdentifier("account.photo-backup")
            .task { await backup.refreshProgress() }
        }
    }

    #if DEBUG
        #Preview("Backup in Account") {
            PreviewShell {
                NavigationStack { Form { PhotoBackupStatusRow() } }
                    .environment(PhotoBackupPreviewData.session())
            }
        }
    #endif
#endif
