import Foundation

public struct AdministrativeFileDetail: Decodable, Hashable, Sendable {
    public let entry: AdministrativeFileEntry
    public let absolutePath: String
    public let createdAt: Date?
    public let linkedEntities: [AdministrativeFileLinkedEntity]
    public let canPreview: Bool
    public let directoryFileCount: Int64?
    public let directoryTotalSizeBytes: Int64?
}

extension AdministrativeFileDetail {
    private enum CodingKeys: String, CodingKey {
        case entry, absolutePath, createdAt, linkedEntities, canPreview, directoryFileCount, directoryTotalSizeBytes
    }

    public init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        entry = try fields.decode(AdministrativeFileEntry.self, forKey: .entry)
        absolutePath = try fields.decode(String.self, forKey: .absolutePath)
        createdAt = try fields.decodeIfPresent(Date.self, forKey: .createdAt)
        linkedEntities = try fields.decode([AdministrativeFileLinkedEntity].self, forKey: .linkedEntities)
        canPreview = try fields.decode(Bool.self, forKey: .canPreview)
        directoryFileCount = try PrismediaDecoding.optionalInteger64(from: fields, forKey: .directoryFileCount)
        directoryTotalSizeBytes = try PrismediaDecoding.optionalInteger64(from: fields, forKey: .directoryTotalSizeBytes)
    }
}
