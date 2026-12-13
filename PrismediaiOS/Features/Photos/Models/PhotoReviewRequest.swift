import Foundation

struct PhotoReviewRequest: Encodable, Sendable {
    let excludedPhotoIds: [UUID]
}
