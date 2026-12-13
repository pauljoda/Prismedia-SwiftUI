import Foundation

struct PhotoReviewListRequest: Encodable, Sendable {
    let list: String
    let excludedPhotoIds: [UUID]
    let limit: Int
}
