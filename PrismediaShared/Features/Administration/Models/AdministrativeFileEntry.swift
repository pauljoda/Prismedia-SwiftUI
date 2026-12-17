import Foundation

public struct AdministrativeFileEntry: Codable, Identifiable, Hashable, Sendable {
    public var id: String { "\(rootID.uuidString):\(path)" }
    public let rootID: UUID
    public let path: String
    public let name: String
    public let kind: String
    public let sizeBytes: Int64?
    public let mimeType: String?
    public let modifiedAt: Date?
    public let excluded: Bool

    enum CodingKeys: String, CodingKey {
        case rootID = "rootId"
        case path, name, kind, sizeBytes, mimeType, modifiedAt, excluded
    }

    public var isDirectory: Bool { kind.caseInsensitiveCompare("directory") == .orderedSame }
}

extension AdministrativeFileEntry {
    public init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        rootID = try fields.decode(UUID.self, forKey: .rootID)
        path = try fields.decode(String.self, forKey: .path)
        name = try fields.decode(String.self, forKey: .name)
        kind = try fields.decode(String.self, forKey: .kind)
        sizeBytes = try PrismediaDecoding.optionalInteger64(from: fields, forKey: .sizeBytes)
        mimeType = try fields.decodeIfPresent(String.self, forKey: .mimeType)
        modifiedAt = try fields.decodeIfPresent(Date.self, forKey: .modifiedAt)
        excluded = try fields.decodeIfPresent(Bool.self, forKey: .excluded) ?? false
    }
}
