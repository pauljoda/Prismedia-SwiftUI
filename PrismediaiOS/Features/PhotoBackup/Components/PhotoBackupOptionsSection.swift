import SwiftUI

/// What to back up, and over which networks.
struct PhotoBackupOptionsSection: View {
    @Binding var includesVideos: Bool
    @Binding var includesLivePhotoVideos: Bool
    @Binding var allowsCellular: Bool

    var body: some View {
        Section {
            Toggle("Include Videos", isOn: $includesVideos)
            Toggle("Include Live Photo Motion", isOn: $includesLivePhotoVideos)
            Toggle("Use Cellular Data", isOn: $allowsCellular)
        } header: {
            Text("Backup Options")
        } footer: {
            if !allowsCellular {
                Text("Backup waits for Wi-Fi when only cellular data is available.")
            }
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
