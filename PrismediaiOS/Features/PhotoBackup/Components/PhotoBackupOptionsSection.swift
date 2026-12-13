import SwiftUI

/// What to back up, and over which networks.
struct PhotoBackupOptionsSection: View {
    @Binding var includesVideos: Bool
    @Binding var includesLivePhotoVideos: Bool
    @Binding var allowsCellular: Bool

    var body: some View {
        Section("Options") {
            Toggle("Videos", isOn: $includesVideos)
            Toggle("Live Photo Videos", isOn: $includesLivePhotoVideos)
            Toggle("Use Cellular Data", isOn: $allowsCellular)
        }
    }
}

#if DEBUG
    #Preview("Photo Backup Options") {
        @Previewable @State var configuration = PhotoBackupConfiguration(
            destination: PhotoBackupDestination(
                library: PhotoBackupPreviewData.library, folder: PhotoBackupPreviewData.folder))
        PreviewShell {
            Form {
                PhotoBackupOptionsSection(
                    includesVideos: $configuration.includesVideos,
                    includesLivePhotoVideos: $configuration.includesLivePhotoVideos,
                    allowsCellular: $configuration.allowsCellular
                )
            }
        }
    }
#endif
