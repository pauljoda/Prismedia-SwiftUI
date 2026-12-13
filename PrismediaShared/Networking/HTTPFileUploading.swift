import Foundation

/// Sends a file as a raw request body without loading it into memory.
public protocol HTTPFileUploading: Sendable {
    func upload(
        for request: URLRequest,
        fromFile fileURL: URL,
        progress: @escaping @Sendable (Double) -> Void
    ) async throws -> (Data, URLResponse)
}
