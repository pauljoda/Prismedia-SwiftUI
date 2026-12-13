import SwiftUI

/// How far the backup is, and a way to start or stop it.
struct PhotoBackupStatusSection: View {
    let backup: PhotoBackupSession

    var body: some View {
        Section {
            PhotoLibraryAccessRow(access: backup.access)
            if backup.access.allowsReading {
                VStack(alignment: .leading, spacing: PrismediaSpacing.small) {
                    Text(title).font(.headline)
                    if let progress = backup.progress {
                        ProgressView(value: progress.fractionCompleted)
                            .accessibilityHidden(true)
                        Text("\(progress.backedUp) of \(progress.total)")
                            .font(.subheadline)
                            .monospacedDigit()
                            .foregroundStyle(PrismediaColor.textSecondary)
                        if progress.failed > 0 {
                            Text("\(progress.failed) couldn't be backed up")
                                .font(.subheadline)
                                .foregroundStyle(PrismediaColor.textSecondary)
                        }
                    }
                }
                .padding(.vertical, PrismediaSpacing.extraSmall)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("photo-backup.status")

                if backup.isRunning {
                    PrismediaButton("Stop", systemImage: "stop.fill", form: .fill) { backup.stop() }
                } else {
                    PrismediaButton("Back Up Now", systemImage: "arrow.up.circle", form: .fill) {
                        backup.startFromUser()
                    }
                }
            } else if backup.access == .undetermined {
                PrismediaButton("Allow Photo Access", systemImage: "photo", form: .fill) {
                    Task {
                        if await backup.requestAccess().allowsReading { backup.startFromUser() }
                    }
                }
            }
        }
    }

    private var title: String {
        switch backup.activity {
        case .running:
            String(localized: "Backing Up")
        case .stopped(let reason):
            reason.message
        case .idle:
            switch backup.progress?.remaining {
            case nil: String(localized: "Checking Photos")
            case 0: String(localized: "Backed Up")
            default: String(localized: "Not Finished")
            }
        }
    }
}

#if DEBUG
    #Preview("Photo Backup Status") {
        @Previewable @State var backup = PhotoBackupPreviewData.session()
        PreviewShell {
            Form { PhotoBackupStatusSection(backup: backup) }
                .task {
                    await backup.turnOn(
                        PhotoBackupConfiguration(
                            destination: PhotoBackupDestination(
                                library: PhotoBackupPreviewData.library, folder: PhotoBackupPreviewData.folder)),
                        isNewFolder: true)
                }
        }
    }
#endif
