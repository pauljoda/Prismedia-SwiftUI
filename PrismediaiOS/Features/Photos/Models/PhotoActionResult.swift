import Foundation

/// What came of a ``PhotoAction``.
enum PhotoActionResult: Sendable {
    /// Details were saved. Has the day the earliest photo moved to, when that is another one.
    case edited(LocalDay?)
    case addedToAlbum
    /// These photos are gone.
    case deleted([UUID])
}
