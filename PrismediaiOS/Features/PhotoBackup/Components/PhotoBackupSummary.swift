#if os(iOS)
    import SwiftUI

    /// A short summary without filenames, paths or another user's backup details.
    struct PhotoBackupSummary: View {
        let backup: PhotoBackupSession

        private var status: PhotoBackupStatus { PhotoBackupStatus(backup) }

        var body: some View {
            HStack(spacing: PrismediaSpacing.medium) {
                Image(systemName: status.systemImage)
                    .font(.title3)
                    .foregroundStyle(status == .attention ? PrismediaColor.warning : PrismediaColor.materialSpectrumYellow)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
                    Text("Photo Backup").font(.headline)
                    Text(status.detail(for: backup))
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(PrismediaColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect)
            .accessibilityElement(children: .combine)
        }
    }

    #if DEBUG
        #Preview("Photo Backup · Large Text") {
            PreviewShell {
                PhotoBackupSummary(backup: PhotoBackupPreviewData.session())
                    .dynamicTypeSize(.accessibility2)
            }
        }
    #endif
#endif
