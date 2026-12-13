import Foundation

public struct URLSessionHTTPFileUploader: HTTPFileUploading {
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func upload(
        for request: URLRequest,
        fromFile fileURL: URL,
        progress: @escaping @Sendable (Double) -> Void
    ) async throws -> (Data, URLResponse) {
        try await session.upload(
            for: request, fromFile: fileURL, delegate: HTTPFileUploadProgressDelegate(progress: progress))
    }
}
