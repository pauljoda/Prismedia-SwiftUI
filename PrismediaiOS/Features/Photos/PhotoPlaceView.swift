#if os(iOS)
    import SwiftUI

    /// The photos taken around one place.
    struct PhotoPlaceView: View {
        let place: PhotoMapPlace
        /// Only photos from these days, or nil for all.
        let days: PhotoDayRange?
        let photos: PhotosDependencies

        var body: some View {
            PhotoBrowser(photos: photos, scope: scope) {
                PhotoHeading(title: place.title, facts: facts) {}
            }
            .navigationTitle(place.title)
        }

        private var facts: [String] {
            [place.days.map(PhotoDateText.days), place.count.formatted()].compactMap(\.self)
        }

        private var scope: PhotoFilters {
            var scope = PhotoFilters()
            scope.area = place.area
            scope.days = days
            return scope
        }
    }

    #if DEBUG
        #Preview("Photo Place") {
            PhotosPreview { PhotoPlaceView(place: PhotosPreviewLibrary.places[0], days: nil, photos: $0) }
        }
    #endif
#endif
