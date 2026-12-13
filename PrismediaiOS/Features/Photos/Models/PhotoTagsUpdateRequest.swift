import Foundation

struct PhotoTagsUpdateRequest: Encodable, Sendable {
    let photoIds: [UUID]
    let add: [String]
    let remove: [String]
}
