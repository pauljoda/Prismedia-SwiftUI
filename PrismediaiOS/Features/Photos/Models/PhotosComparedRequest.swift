import Foundation

struct PhotosComparedRequest: Encodable, Sendable {
    let photoIds: [UUID]
    let compared: Bool
}
