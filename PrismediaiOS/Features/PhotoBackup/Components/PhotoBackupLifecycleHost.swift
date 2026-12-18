#if os(iOS)
    import Network
    import SwiftUI

    /// Keeps photo backup connected to the signed-in account and running while the app is open.
    struct PhotoBackupLifecycleHost<Content: View>: View {
        @Environment(PrismediaAppEnvironment.self) private var environment
        @Environment(\.scenePhase) private var scenePhase

        let backup: PhotoBackupComposition
        private let content: Content

        init(backup: PhotoBackupComposition, @ViewBuilder content: () -> Content) {
            self.backup = backup
            self.content = content()
        }

        var body: some View {
            content
                .environment(backup.session)
                .onChange(of: environment.session, initial: true) { connect() }
                .onChange(of: environment.isRestoringSession) { connect() }
                .onChange(of: environment.allowsNsfwContent) { connect() }
                .onChange(of: scenePhase) { _, phase in
                    switch phase {
                    case .active:
                        backup.backgroundTasks.appDidBecomeActive()
                        backup.session.start()
                    case .background:
                        backup.backgroundTasks.appDidEnterBackground()
                    default:
                        break
                    }
                }
                .task {
                    for await path in NWPathMonitor() where path.status == .satisfied {
                        backup.session.resumeIfStopped()
                    }
                }
        }

        private func connect() {
            guard !environment.isRestoringSession else { return }
            guard let session = environment.session, let account = PhotoBackupAccount(session: session),
                  let client = environment.client else {
                backup.session.connect(account: nil, service: nil)
                return
            }
            backup.session.connect(account: account, service: PhotoBackupService(client: client))
            if scenePhase == .active { backup.session.start() }
        }
    }

    #if DEBUG
        #Preview("Photo Backup Lifecycle") {
            PreviewShell {
                PhotoBackupLifecycleHost(backup: PhotoBackupComposition(session: PhotoBackupPreviewData.session())) {
                    ContentUnavailableView("Photo Backup", systemImage: "photo.on.rectangle.angled")
                }
            }
        }
    #endif
#endif
