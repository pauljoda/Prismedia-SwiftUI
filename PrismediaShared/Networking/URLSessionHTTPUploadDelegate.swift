import Foundation

final class URLSessionHTTPUploadDelegate: NSObject, URLSessionDataDelegate, @unchecked Sendable {
    private let body: HTTPMultipartUploadBody
    private let progress: @Sendable (Double) -> Void
    private let lock = NSLock()
    private var responseData = Data()
    private var response: URLResponse?
    private var continuation: CheckedContinuation<(Data, URLResponse), any Error>?
    private var finished = false
    private var bodyStream: HTTPMultipartBodyStream?
    private var sourceFailure: (any Error)?
    private var reportedPercent = -1

    init(body: HTTPMultipartUploadBody, progress: @escaping @Sendable (Double) -> Void) {
        self.body = body
        self.progress = progress
    }

    func begin(_ continuation: CheckedContinuation<(Data, URLResponse), any Error>) {
        lock.withLock { self.continuation = continuation }
    }

    func urlSession(
        _ session: URLSession,
        dataTask: URLSessionDataTask,
        didReceive response: URLResponse,
        completionHandler: @escaping (URLSession.ResponseDisposition) -> Void
    ) {
        lock.withLock { self.response = response }
        completionHandler(.allow)
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        lock.withLock { responseData.append(data) }
    }

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        didSendBodyData bytesSent: Int64,
        totalBytesSent: Int64,
        totalBytesExpectedToSend: Int64
    ) {
        let expected = totalBytesExpectedToSend > 0 ? totalBytesExpectedToSend : body.contentLength
        guard expected > 0 else { return }
        let fraction = min(max(Double(totalBytesSent) / Double(expected), 0), 1)
        // URLSession reports every few kilobytes; one update per percent keeps the main actor free.
        let percent = Int(fraction * 100)
        let isNewPercent = lock.withLock {
            guard percent != reportedPercent else { return false }
            reportedPercent = percent
            return true
        }
        if isNewPercent { progress(fraction) }
    }

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        needNewBodyStream completionHandler: @escaping (InputStream?) -> Void
    ) {
        let stream = body.makeStream { [weak self, weak task] error in
            self?.recordSourceFailure(error)
            task?.cancel()
        }
        let previous = lock.withLock {
            let previous = bodyStream
            bodyStream = stream
            return previous
        }
        previous?.stop()
        stream.start()
        completionHandler(stream.inputStream)
    }

    private func recordSourceFailure(_ error: any Error) {
        lock.withLock { sourceFailure = error }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: (any Error)?) {
        let bodyStream = lock.withLock {
            defer { self.bodyStream = nil }
            return self.bodyStream
        }
        bodyStream?.stop()
        let completion: (CheckedContinuation<(Data, URLResponse), any Error>?, Data, URLResponse?) = lock.withLock {
            guard !finished else { return (nil, Data(), nil) }
            finished = true
            let value = (continuation, responseData, response)
            continuation = nil
            return value
        }
        guard let continuation = completion.0 else { return }
        if let error {
            // A body that could not be read cancels the task; report why instead of "cancelled".
            continuation.resume(throwing: lock.withLock { sourceFailure } ?? error)
        } else if let response = completion.2 {
            continuation.resume(returning: (completion.1, response))
        } else {
            continuation.resume(throwing: URLError(.badServerResponse))
        }
    }
}
