#if os(iOS)
    import SwiftUI

    /// One page of the Photos section.
    struct PhotosDestinationView: View {
        let destination: PhotosDestination
        let photos: PhotosDependencies
        /// Whether this account may back up photos from this device.
        let allowsBackup: Bool

        var body: some View {
            switch destination {
            case .timeline, .albums, .map, .tags, .review:
                PhotosTimelineView(photos: photos, allowsBackup: allowsBackup)
            }
        }
    }
#endif
