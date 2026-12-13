import Foundation

struct PhotoSelectionRequest: Encodable, Sendable {
    let photoIds: [UUID]
    /// How far the dates are about to be moved.
    let shiftMinutes: Int
}
