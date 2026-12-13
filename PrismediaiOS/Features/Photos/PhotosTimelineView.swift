#if os(iOS)
    import SwiftUI

    /// Every photo in the order it was taken.
    struct PhotosTimelineView: View {
        @Environment(PhotoBackupSession.self) private var backup
        let photos: PhotosDependencies
        /// Whether this account may back up photos from this device.
        let allowsBackup: Bool

        var body: some View {
            PhotoBrowser(photos: photos, showsAnniversaries: true) {
                if allowsBackup { PhotoBackupCard(backup: backup) }
            }
            .navigationTitle("Timeline")
            .toolbar {
                if allowsBackup {
                    ToolbarItem(placement: .topBarLeading) { PhotoBackupButton() }
                }
            }
        }
    }
#endif
