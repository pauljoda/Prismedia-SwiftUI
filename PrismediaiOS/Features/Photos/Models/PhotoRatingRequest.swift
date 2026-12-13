import Foundation

struct PhotoRatingRequest: Encodable, Sendable {
    let photoIds: [UUID]
    /// Rating from 1 to 5, or nil to take ratings back.
    let value: Int?
}
