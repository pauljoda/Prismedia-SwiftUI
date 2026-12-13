import Foundation

struct PhotoDateShiftRequest: Encodable, Sendable {
    let photoIds: [UUID]
    let firstTakenAt: LocalDateTime
    let minutes: Int
}
