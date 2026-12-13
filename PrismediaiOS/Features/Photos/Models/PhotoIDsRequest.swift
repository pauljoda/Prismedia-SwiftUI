import Foundation

/// Photos a question is about.
struct PhotoIDsRequest: Encodable, Sendable {
    let photoIds: [UUID]
}
