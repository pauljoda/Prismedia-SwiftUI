import Foundation

struct PhotosKeptRequest: Encodable, Sendable {
    let photoIds: [UUID]
    let kept: Bool
}
