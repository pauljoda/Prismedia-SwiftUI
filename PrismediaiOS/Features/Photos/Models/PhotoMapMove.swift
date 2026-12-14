import Foundation

/// Asks the map to go somewhere.
struct PhotoMapMove: Equatable, Sendable {
    enum Target: Equatable, Sendable {
        /// Shows all of an area.
        case area(PhotoArea)
        /// Goes back to where the map was.
        case camera(PhotoMapCamera)
        /// Moves just far enough to see a place.
        case place(PhotoMapPlace)
    }

    let id = UUID()
    let target: Target
    var isAnimated = true

    static func == (left: PhotoMapMove, right: PhotoMapMove) -> Bool { left.id == right.id }
}
