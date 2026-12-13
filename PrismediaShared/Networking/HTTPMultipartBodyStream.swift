import Foundation

/// Feeds a multipart body to URLSession through a bound stream pair, so a file of any size is
/// uploaded with one small buffer in memory and no second copy on disk.
///
/// URLSession needs a system-created `InputStream`: it sets a delegate and schedules the stream
/// itself, and an `InputStream` subclass raises an Objective-C exception on the first of those
/// calls, which ends the app.
final class HTTPMultipartBodyStream: NSObject, StreamDelegate, @unchecked Sendable {
    private static let bufferSize = 256 * 1_024

    /// The end URLSession reads from.
    let inputStream: InputStream

    // Everything below is confined to `queue` once `start()` has been called.
    private let queue = DispatchQueue(label: "com.pauljoda.Prismedia.multipart-body", qos: .userInitiated)
    private let outputStream: OutputStream
    private let onSourceFailure: @Sendable (any Error) -> Void
    private var remainingSegments: ArraySlice<HTTPMultipartStreamSegment>
    private var pending = Data()
    private var file: (handle: FileHandle, name: String, remainingBytes: Int64)?
    private var isFinished = false

    /// - Parameter onSourceFailure: Called once when a file cannot be read in full. The stream is
    ///   left open, so the receiver must cancel the request rather than let a short body complete.
    init(
        segments: [HTTPMultipartStreamSegment],
        onSourceFailure: @escaping @Sendable (any Error) -> Void
    ) {
        var input: InputStream?
        var output: OutputStream?
        Stream.getBoundStreams(withBufferSize: Self.bufferSize, inputStream: &input, outputStream: &output)
        guard let input, let output else {
            preconditionFailure("Foundation did not create a bound stream pair.")
        }
        inputStream = input
        outputStream = output
        remainingSegments = segments[...]
        self.onSourceFailure = onSourceFailure
        super.init()
    }

    /// Call before handing `inputStream` over, so the writing end is open when reading begins.
    func start() {
        queue.sync {
            outputStream.delegate = self
            // Schedule before opening: the first space-available event is not repeated, and
            // missing it stalls the upload until the request times out.
            CFWriteStreamSetDispatchQueue(outputStream, queue)
            outputStream.open()
        }
    }

    /// Stops reading and releases the open file. Safe to call more than once.
    func stop() {
        queue.async { [self] in finish() }
    }

    func stream(_ stream: Stream, handle eventCode: Stream.Event) {
        guard !isFinished else { return }
        switch eventCode {
        case .hasSpaceAvailable:
            writeNextBytes()
        case .errorOccurred, .endEncountered:
            // URLSession closed its end; the task reports the reason.
            finish()
        default:
            break
        }
    }

    private func writeNextBytes() {
        do {
            if pending.isEmpty {
                guard let next = try nextChunk() else {
                    finish()
                    return
                }
                pending = next
            }
        } catch {
            closeFile()
            isFinished = true
            onSourceFailure(error)
            return
        }

        let count = pending.withUnsafeBytes { bytes in
            outputStream.write(bytes.bindMemory(to: UInt8.self).baseAddress!, maxLength: bytes.count)
        }
        if count < 0 {
            finish()
        } else {
            pending = Data(pending.dropFirst(count))
        }
    }

    /// The next non-empty run of body bytes, or `nil` after the last one.
    private func nextChunk() throws -> Data? {
        while true {
            if let chunk = try nextFileChunk() { return chunk }
            guard let segment = remainingSegments.popFirst() else { return nil }
            switch segment {
            case .data(let data):
                if !data.isEmpty { return data }
            case .file(let url, let sizeBytes):
                file = (try FileHandle(forReadingFrom: url), url.lastPathComponent, sizeBytes)
            }
        }
    }

    /// Reads exactly the declared number of bytes, because Content-Length was sent from it.
    private func nextFileChunk() throws -> Data? {
        guard let current = file else { return nil }
        let wanted = Int(min(Int64(Self.bufferSize), current.remainingBytes))
        // At the declared end, one more byte would mean the file has grown.
        let chunk = try current.handle.read(upToCount: max(wanted, 1)) ?? Data()
        guard chunk.isEmpty == (wanted == 0) else {
            throw HTTPMultipartUploadError.sourceChanged(current.name)
        }
        if chunk.isEmpty {
            closeFile()
            return nil
        }
        file?.remainingBytes -= Int64(chunk.count)
        return chunk
    }

    private func finish() {
        isFinished = true
        closeFile()
        pending = Data()
        outputStream.delegate = nil
        CFWriteStreamSetDispatchQueue(outputStream, nil)
        outputStream.close()
    }

    private func closeFile() {
        try? file?.handle.close()
        file = nil
    }
}
