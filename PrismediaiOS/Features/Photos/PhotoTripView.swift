#if os(iOS)
    import SwiftUI

    /// The photos of one trip.
    struct PhotoTripView: View {
        @Environment(PrismediaAppRouter.self) private var router
        @State private var isNaming = false
        @State private var hasAlbum = false
        let trip: PhotoTrip
        let photos: PhotosDependencies

        var body: some View {
            PhotoBrowser(photos: photos, scope: scope) {
                PhotoHeading(title: trip.name, facts: [PhotoDateText.days(trip.days), trip.count.formatted()]) {
                    if !hasAlbum, trip.albumId == nil {
                        Button("Make Album", systemImage: "rectangle.stack.badge.plus") { isNaming = true }
                            .labelStyle(.iconOnly)
                            .font(.title3)
                            .frame(minWidth: 44, minHeight: 44)
                    }
                }
            }
            .navigationTitle(trip.name)
            .photoAlbumName("New Album", suggestion: trip.name, isPresented: $isNaming) { name in
                let id = try await photos.service.createAlbum(from: trip, named: name)
                photos.detail.onEntityMutated()
                hasAlbum = true
                router.open(page: PhotosRoute.album(try await photos.service.album(id)))
            }
        }

        private var scope: PhotoFilters {
            var scope = PhotoFilters()
            scope.days = trip.days
            return scope
        }
    }

    #if DEBUG
        #Preview("Photo Trip") {
            PhotosPreview { PhotoTripView(trip: PhotosPreviewLibrary.trips[0], photos: $0) }
        }
    #endif
#endif
