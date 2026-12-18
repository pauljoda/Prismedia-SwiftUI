#if os(iOS)
    import SwiftUI

    /// The summary opens settings in every state. Run controls are separate tap targets.
    struct PhotoBackupCard: View {
        @Environment(PhotosPresenter.self) private var presenter
        @Environment(\.dynamicTypeSize) private var typeSize
        let backup: PhotoBackupSession

        var body: some View {
            VStack(spacing: PrismediaSpacing.small) {
                let layout = typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: PrismediaSpacing.medium))
                    : AnyLayout(HStackLayout(spacing: PrismediaSpacing.medium))
                layout {
                    Button(action: presenter.openPhotoBackup) {
                        HStack(spacing: PrismediaSpacing.small) {
                            PhotoBackupSummary(backup: backup)
                            if backup.configuration != nil {
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(PrismediaColor.textMuted)
                                    .accessibilityHidden(true)
                            }
                        }
                        .padding(PrismediaSpacing.medium)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("photos.backup.open")

                    if backup.configuration == nil {
                        PrismediaButton("Dismiss Photo Backup suggestion", systemImage: "xmark", form: .compactIcon) {
                            backup.dismissSetup()
                        }
                        .accessibilityIdentifier("photos.backup.dismiss")
                        .padding(.trailing, PrismediaSpacing.medium)
                    } else if backup.isRunning {
                        PrismediaButton("Stop Backup", systemImage: "stop.fill", form: .compactIcon) { backup.stop() }
                            .padding(.trailing, PrismediaSpacing.medium)
                    } else if canRetry {
                        PrismediaButton("Try Again") { backup.startFromUser() }
                            .padding(.trailing, PrismediaSpacing.medium)
                    }
                }
                if backup.isRunning, let progress = backup.progress {
                    ProgressView(value: progress.fractionCompleted)
                        .padding(.horizontal, PrismediaSpacing.medium)
                        .padding(.bottom, PrismediaSpacing.medium)
                        .accessibilityHidden(true)
                }
            }
            .prismediaPanel()
            .padding(.horizontal, PrismediaSpacing.large)
            .padding(.vertical, PrismediaSpacing.small)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("photos.backup-card")
        }

        private var canRetry: Bool {
            guard backup.access.allowsReading, PhotoBackupStatus(backup) == .attention else { return false }
            return switch backup.activity {
            case .stopped(.signedOut), .stopped(.notPermitted), .stopped(.folderMissing): false
            default: true
            }
        }
    }
#endif

#if DEBUG && os(iOS)
    #Preview("Photo Backup Card") {
        @Previewable @State var backup = PhotoBackupPreviewData.session()
        PhotosPreview { _ in PhotoBackupCard(backup: backup) }
            .task {
                await backup.turnOn(
                    PhotoBackupConfiguration(
                        destination: PhotoBackupDestination(
                            library: PhotoBackupPreviewData.library, folder: PhotoBackupPreviewData.folder)),
                    isNewFolder: true)
            }
    }
#endif
