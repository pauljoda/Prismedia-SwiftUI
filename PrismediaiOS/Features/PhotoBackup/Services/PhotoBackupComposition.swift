#if os(iOS)
    import Foundation

    /// The app's one photo backup, kept outside the interface so that background launches can use it.
    @MainActor
    final class PhotoBackupComposition {
        let session: PhotoBackupSession
        let backgroundTasks: PhotoBackupBackgroundTasks

        init(session: PhotoBackupSession) {
            self.session = session
            backgroundTasks = PhotoBackupBackgroundTasks(session: session)
        }

        convenience init() {
            PhotoBackupRunner.removeAbandonedFiles()
            self.init(
                session: PhotoBackupSession(
                    source: PhotoKitBackupSource(),
                    configurations: PhotoBackupConfigurationStore(defaults: .standard),
                    ledger: PhotoBackupLedgerStore(
                        directory: URL.applicationSupportDirectory.appending(path: "PhotoBackup"))
                ))
        }
    }
#endif
