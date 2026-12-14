import MapKit
import Observation
import SwiftUI

/// What a person is looking at on the map. It outlives the page when an iPhone is folded.
@Observable
@MainActor
final class PhotoMapVisit {
    /// What was chosen in the menu.
    var choices = PhotoFilters()
    var days: PhotoDayRange?
    var selected: PhotoMapPlace?
    /// What was chosen for trips. Until then it follows from the room there is.
    var showsTrips: Bool?
    @ObservationIgnored var camera: MapCamera?
    /// Whether the map was not moved since it went to everything there is.
    @ObservationIgnored var showsEverything = false

    /// Everything that decides which photos are shown.
    var filters: PhotoFilters {
        var filters = choices
        filters.days = days
        return filters
    }
}
