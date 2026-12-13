import Foundation

/// How much of the photo library the person lets the app read.
enum PhotoLibraryAccess: Equatable, Sendable {
    case undetermined
    case denied
    case limited
    case full

    var allowsReading: Bool { self == .limited || self == .full }
}
