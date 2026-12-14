#if os(iOS)
    import SwiftUI

    /// One page of the Photos section, and the way to every page it leads to.
    struct PhotosDestinationView: View {
        let destination: PhotosDestination
        let photos: PhotosDependencies
        /// Whether this account may back up photos from this device.
        let allowsBackup: Bool

        var body: some View {
            Group {
                switch destination {
                case .timeline: PhotosTimelineView(photos: photos, allowsBackup: allowsBackup)
                case .albums: PhotoAlbumsView(photos: photos)
                case .map: PhotoMapView(photos: photos)
                case .tags: PhotoTagsView(photos: photos)
                case .review: PhotoReviewView(photos: photos)
                }
            }
            .navigationDestination(for: PhotosRoute.self) { route in
                switch route {
                case .album(let album): PhotoAlbumView(album, photos: photos)
                case .trip(let trip): PhotoTripView(trip: trip, photos: photos)
                case .tag(let tag): PhotoTagView(tag, photos: photos)
                case .place(let place, let days): PhotoPlaceView(place: place, days: days, photos: photos)
                case .review: PhotoReviewView(photos: photos)
                case .reviewPage(.list(let list)) where list.isGrouped:
                    PhotoReviewGroupsView(list: list, photos: photos)
                case .reviewPage(.list(let list)): PhotoReviewDeckView(list: list, photos: photos)
                case .reviewPage(.trash): PhotoTrashView(photos: photos)
                }
            }
        }
    }
#endif
