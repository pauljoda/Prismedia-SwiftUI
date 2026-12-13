import Foundation

struct PhotoPlaceRequest: Encodable, Sendable {
    let photoIds: [UUID]
    /// Degrees; nil for both goes back to what the files say.
    let latitude: Double?
    let longitude: Double?
    let onlyMissing: Bool
}
