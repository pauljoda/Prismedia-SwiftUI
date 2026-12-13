import Foundation

struct PhotoDateRequest: Encodable, Sendable {
    let photoIds: [UUID]
    /// Local time where the photos were taken; nil goes back to what their files say.
    let takenAt: LocalDateTime?
}
