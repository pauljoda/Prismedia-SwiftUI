#if os(iOS)
    import SwiftUI

    /// The photos of one trip.
    struct PhotoTripView: View {
        @Environment(PrismediaAppRouter.self) private var router
        @Environment(PrismediaAppEnvironment.self) private var environment
        @State private var trip: PhotoTrip
        @State private var isNaming = false
        let photos: PhotosDependencies

        init(trip: PhotoTrip, photos: PhotosDependencies) {
            self.photos = photos
            _trip = State(initialValue: trip)
        }

        var body: some View {
            PhotoBrowser(photos: photos, scope: scope) {
                PhotoHeading(title: trip.name, facts: [PhotoDateText.days(trip.days), trip.count.formatted()]) {
                    if let isRenamed = trip.isRenamed {
                        PhotoRenameButton(title: "Rename Trip", name: trip.name, isRenamed: isRenamed) { name in
                            try await photos.service.rename(trip, to: name)
                            photos.detail.onEntityMutated()
                        }
                    }
                    if trip.albumId == nil {
                        Button("Make Album", systemImage: "rectangle.stack.badge.plus") { isNaming = true }
                            .labelStyle(.iconOnly)
                            .font(.title3)
                            .frame(minWidth: 44, minHeight: 44)
                    }
                }
            }
            .navigationTitle(trip.name)
            .task(id: environment.contentRevision) {
                // Its name or album can have changed since the page that led here was read.
                let trips = try? await photos.service.trips()
                if let current = trips?.first(where: { $0.days == trip.days }) { trip = current }
            }
            .photoName("New Album", suggestion: trip.name, isPresented: $isNaming) { name in
                let id = try await photos.service.createAlbum(from: trip, named: name)
                photos.detail.onEntityMutated()
                trip.albumId = id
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
