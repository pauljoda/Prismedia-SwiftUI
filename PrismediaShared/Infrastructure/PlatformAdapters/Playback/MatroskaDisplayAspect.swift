import Foundation

/// VLC can invert the pixel ratio when Matroska stores a display ratio (unit 3).
/// Read only the single video track's explicit ratio, never infer one from resolution.
enum MatroskaDisplayAspect {
    static func load(from source: VideoCompatibilityPlaybackRequest, width: UInt32, height: UInt32) async throws -> String? {
        let limit = 65536
        var request = URLRequest(url: source.url, timeoutInterval: 5)
        request.allHTTPHeaderFields = source.httpHeaders
        request.setValue("bytes=0-\(limit - 1)", forHTTPHeaderField: "Range")
        let (bytes, response) = try await URLSession.shared.bytes(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 206,
            http.value(forHTTPHeaderField: "Content-Range")?.hasPrefix("bytes 0-") == true
        else { return nil }

        var header = Data()
        for try await byte in bytes {
            header.append(byte)
            if header.count == limit { break }
        }
        return ratio(in: header, width: width, height: height)
    }

    static func ratio(in data: Data, width: UInt32, height: UInt32) -> String? {
        // Segment and Tracks may extend beyond the prefix. Require complete Tracks
        // before deciding there is a unique video track.
        guard let segment = elements(data, allowPartialSegment: true)?[0x18538067]?.first,
            let tracks = elements(segment, stopAtTracks: true)?[0x1654AE6B]?.first,
            let entries = elements(tracks)?[0xAE]
        else { return nil }
        var video: Data?
        for entry in entries {
            guard let fields = elements(entry), let type = integer(fields[0x83]) else { return nil }
            if type == 1 {
                guard video == nil, let info = fields[0xE0], info.count == 1 else { return nil }
                video = info[0]
            }
        }
        guard let video, let fields = elements(video),
            integer(fields[0xB0]) == width, integer(fields[0xBA]) == height,
            integer(fields[0x54B2]) == 3,
            let x = integer(fields[0x54B0]), let y = integer(fields[0x54BA]),
            x > 0, y > 0, x <= 65535, y <= 65535
        else { return nil }
        return "\(x):\(y)"
    }

    private static func integer(_ values: [Data]?) -> UInt32? {
        guard let values, values.count == 1, (1...4).contains(values[0].count) else { return nil }
        return values[0].reduce(UInt32.zero) { ($0 << 8) | UInt32($1) }
    }

    /// EBML identifiers keep the length marker, sizes discard it.
    private static func elements(
        _ data: Data, allowPartialSegment: Bool = false, stopAtTracks: Bool = false
    ) -> [Int: [Data]]? {
        var cursor = data.startIndex
        var result: [Int: [Data]] = [:]
        func read(id: Bool) -> Int? {
            guard cursor < data.endIndex else { return nil }
            let first = data[cursor]
            let length = first.leadingZeroBitCount + 1
            guard length <= (id ? 4 : 8), length <= data.endIndex - cursor else { return nil }
            var value = Int(first)
            if !id { value &= 0xFF >> length }
            cursor += 1
            for _ in 1..<length {
                value = (value << 8) | Int(data[cursor])
                cursor += 1
            }
            return value
        }
        while cursor < data.endIndex {
            guard let id = read(id: true), let size = read(id: false) else { return nil }
            let partial = allowPartialSegment && id == 0x18538067
            guard partial || size <= data.endIndex - cursor else { return nil }
            let end = min(cursor + size, data.endIndex)
            result[id, default: []].append(data[cursor..<end])
            if partial || (stopAtTracks && id == 0x1654AE6B) { break }
            cursor = end
        }
        return result
    }
}
