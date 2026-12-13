import Foundation

/// A photo library file written to temporary storage, ready to send.
struct PhotoBackupExport: Equatable, Sendable {
    let fileURL: URL
    let name: String
    let sizeBytes: Int64
    let sha256: String
    let capturedAt: Date?
}
