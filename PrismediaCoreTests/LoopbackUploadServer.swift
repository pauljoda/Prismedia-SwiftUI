import Foundation
import Network

/// A one-response HTTP server on 127.0.0.1, for tests that must run the real URLSession upload path.
final class LoopbackUploadServer: @unchecked Sendable {
    private let listener: NWListener
    private let responseJSON: String
    private let queue = DispatchQueue(label: "LoopbackUploadServer")
    private let lock = NSLock()
    private var recordedHead: String?
    private var recordedBody = Data()

    var url: URL { URL(string: "http://127.0.0.1:\(listener.port!.rawValue)")! }
    var requestHead: String? { lock.withLock { recordedHead } }
    var requestBody: Data { lock.withLock { recordedBody } }

    private init(responseJSON: String) throws {
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
        listener = try NWListener(using: parameters)
        self.responseJSON = responseJSON
    }

    static func start(responseJSON: String) async throws -> LoopbackUploadServer {
        let server = try LoopbackUploadServer(responseJSON: responseJSON)
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
            server.listener.stateUpdateHandler = { [weak server] state in
                switch state {
                case .ready:
                    server?.listener.stateUpdateHandler = nil
                    continuation.resume()
                case .failed(let error):
                    server?.listener.stateUpdateHandler = nil
                    continuation.resume(throwing: error)
                default:
                    break
                }
            }
            server.listener.newConnectionHandler = { [weak server] connection in
                guard let server else { return }
                connection.start(queue: server.queue)
                server.receive(on: connection, buffered: Data())
            }
            server.listener.start(queue: server.queue)
        }
        return server
    }

    func stop() {
        listener.cancel()
    }

    private func receive(on connection: NWConnection, buffered: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 1 << 20) {
            [weak self] data, _, isComplete, error in
            guard let self else { return }
            let request = buffered + (data ?? Data())
            if self.respondIfComplete(to: request, on: connection) { return }
            if isComplete || error != nil {
                connection.cancel()
            } else {
                self.receive(on: connection, buffered: request)
            }
        }
    }

    private func respondIfComplete(to request: Data, on connection: NWConnection) -> Bool {
        guard let headEnd = request.range(of: Data("\r\n\r\n".utf8)) else { return false }
        let head = String(decoding: request[..<headEnd.lowerBound], as: UTF8.self)
        let contentLength = head.components(separatedBy: "\r\n")
            .first { $0.lowercased().hasPrefix("content-length:") }
            .flatMap { Int($0.dropFirst("content-length:".count).trimmingCharacters(in: .whitespaces)) }
        let body = request[headEnd.upperBound...]
        guard let contentLength, body.count >= contentLength else { return false }

        lock.withLock {
            recordedHead = head
            recordedBody = Data(body)
        }
        let response =
            "HTTP/1.1 200 OK\r\nContent-Type: application/json\r\n"
            + "Content-Length: \(responseJSON.utf8.count)\r\nConnection: close\r\n\r\n\(responseJSON)"
        connection.send(content: Data(response.utf8), completion: .contentProcessed { _ in connection.cancel() })
        return true
    }
}
