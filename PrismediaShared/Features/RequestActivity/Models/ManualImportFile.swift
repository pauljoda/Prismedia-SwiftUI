import Foundation

/// A retained download entry, including blocked files that can only be audited.
struct ManualImportFile: Decodable, Identifiable, Sendable {
    let sourceRelativePath: String
    let sizeBytes: Int64
    let canMap: Bool
    let suggestedTargetEntityID: UUID?
    let isDangerous: Bool
    let verificationFailure: String?

    var id: String { sourceRelativePath }
    var isSelectable: Bool { canMap && !isDangerous && !sourceRelativePath.isEmpty }

    private enum CodingKeys: String, CodingKey {
        case sourceRelativePath, sizeBytes, canMap, isDangerous, verificationFailure
        case suggestedTargetEntityID = "suggestedTargetEntityId"
    }

    init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        sourceRelativePath = try fields.decode(String.self, forKey: .sourceRelativePath)
        sizeBytes = try PrismediaDecoding.integer64(from: fields, forKey: .sizeBytes)
        canMap = try fields.decode(Bool.self, forKey: .canMap)
        suggestedTargetEntityID = try fields.decodeIfPresent(UUID.self, forKey: .suggestedTargetEntityID)
        isDangerous = try fields.decodeIfPresent(Bool.self, forKey: .isDangerous) ?? false
        verificationFailure = try fields.decodeIfPresent(String.self, forKey: .verificationFailure)
    }
}
