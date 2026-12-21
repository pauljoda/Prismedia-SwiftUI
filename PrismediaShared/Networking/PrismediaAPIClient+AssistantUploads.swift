import Foundation

extension PrismediaAPIClient {
    private struct Reservation: Encodable {
        let name: String
        let bytes: Int64
    }

    private static let uploads = "/api/assistant/attachments"

    func discardAssistantFile(_ id: UUID) async {
        try? await sendExpectingNoContent(path: Self.uploads + "/" + id.uuidString.lowercased(), method: "DELETE")
    }

    /// Large files stay on disk. Each acknowledgement must match the exact range sent.
    @concurrent
    func stageAssistantFile(_ url: URL, progress: @escaping @MainActor @Sendable (Double) -> Void) async throws -> AssistantUpload {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        let length = try file.seekToEnd()
        guard let size = Int64(exactly: length), size > 0 else { throw URLError(.cannotOpenFile) }
        try file.seek(toOffset: 0)
        try Task.checkCancellation()
        let start = try await send(AssistantUpload.self, path: Self.uploads, method: "POST",
                                   body: Reservation(name: url.lastPathComponent, bytes: size))
        do {
            guard start.received == 0, start.bytes == size else { throw URLError(.badServerResponse) }
            var status = start
            while status.received < size {
                try Task.checkCancellation()
                let count = Int(min(8 * 1024 * 1024, size - status.received))
                guard let data = try file.read(upToCount: count), !data.isEmpty else { throw CocoaError(.fileReadCorruptFile) }
                let next = try await appendBytes(AssistantUpload.self, path: Self.uploads + "/" + start.id.uuidString.lowercased(),
                                                 offset: status.received, data: data)
                guard next.id == start.id, next.bytes == size, next.received == status.received + Int64(data.count) else {
                    throw URLError(.badServerResponse)
                }
                status = next
                await progress(Double(status.received) / Double(size))
            }
            try Task.checkCancellation()
            return status
        } catch {
            Task { await discardAssistantFile(start.id) }
            throw error
        }
    }
}
