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
                if allowsBackup && backup.showsTimelineCard { PhotoBackupCard(backup: backup) }
            }
            .navigationTitle("Timeline")
            .toolbar {
                if allowsBackup {
                    ToolbarItem(placement: .topBarLeading) { PhotoBackupButton() }
                }
            }
        }
    }

    #if DEBUG
        #Preview("Photo Timeline") {
            PhotosPreview { PhotosTimelineView(photos: $0, allowsBackup: false) }
        }

        #Preview("Photo Timeline, Empty") {
            PhotosPreview(.empty) { PhotosTimelineView(photos: $0, allowsBackup: false) }
        }

        #Preview("Photo Timeline, Error") {
            PhotosPreview(.failure) { PhotosTimelineView(photos: $0, allowsBackup: false) }
        }

        #Preview("Photo Timeline, Loading") {
            PhotosPreview(.loading) { PhotosTimelineView(photos: $0, allowsBackup: false) }
        }

        #Preview("Photo Timeline, Large Text") {
            PhotosPreview { PhotosTimelineView(photos: $0, allowsBackup: false) }
                .dynamicTypeSize(.accessibility2)
        }
    #endif
#endif
