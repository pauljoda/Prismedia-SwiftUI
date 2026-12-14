import SwiftUI

/// The photo backup while it runs or when it stopped, above the photos. Otherwise it takes no space.
struct PhotoBackupCard: View {
    let backup: PhotoBackupSession

    var body: some View {
        switch PhotoBackupStatus(backup) {
        case .running:
            card(String(localized: "Backing Up"), systemImage: "arrow.up.circle") {
                if let progress = backup.progress {
                    Text("\(progress.backedUp) of \(progress.total)")
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(PrismediaColor.textSecondary)
                }
                Button("Stop", systemImage: "stop.fill") { backup.stop() }
                    .labelStyle(.iconOnly)
            }
        case .attention:
            card(problem, systemImage: "exclamationmark.circle") {
                if backup.access.allowsReading {
                    Button("Try Again") { backup.startFromUser() }.font(.subheadline.weight(.semibold))
                }
            }
        case .off, .waiting, .done:
            EmptyView()
        }
    }

    private var problem: String {
        guard backup.access.allowsReading else { return String(localized: "Prismedia can't read your photos") }
        guard case .stopped(let reason) = backup.activity else { return "" }
        return reason.message
    }

    private func card(
        _ title: String, systemImage: String, @ViewBuilder trailing: () -> some View
    ) -> some View {
        VStack(spacing: PrismediaSpacing.small) {
            HStack(spacing: PrismediaSpacing.medium) {
                Label(title, systemImage: systemImage).font(.subheadline.weight(.semibold))
                Spacer(minLength: PrismediaSpacing.small)
                trailing()
            }
            if backup.isRunning, let progress = backup.progress {
                ProgressView(value: progress.fractionCompleted).accessibilityHidden(true)
            }
        }
        .padding(PrismediaSpacing.medium)
        .background(PrismediaColor.groupedContentBackground, in: .rect(cornerRadius: PrismediaRadius.control))
        .padding(.horizontal, PrismediaSpacing.large)
        .padding(.vertical, PrismediaSpacing.small)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("photos.backup-card")
    }
}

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
