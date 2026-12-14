import MapKit
import SwiftUI

/// Asks the map to go somewhere.
struct PhotoMapMove: Equatable {
    enum Target {
        /// Shows all of an area. If it is too large for that, shows as many of these places as fit.
        case area(PhotoArea, places: [PhotoMapPlace] = [])
        /// Goes back to where the map was.
        case camera(MapCamera)
        /// Moves just far enough to see a place.
        case place(PhotoMapPlace)
    }

    let id = UUID()
    let target: Target
    var isAnimated = true

    static func == (left: PhotoMapMove, right: PhotoMapMove) -> Bool { left.id == right.id }
}
