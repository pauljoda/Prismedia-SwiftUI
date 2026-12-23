import Foundation

/// An immutable server proposal with the exact submitted values for inspection.
public struct AssistantProposal: Decodable, Identifiable, Hashable, Sendable {
    public let id: UUID
    public let summary: String
    public let status: String
    public let targets: [JSONValue]
    public let values: JSONValue
    public let result: String?
    public let canUndo: Bool?

    /// What a correction changes, or nil for any other change.
    var correction: AssistantDetailsEdit? { values["details"]?.decoded(as: AssistantDetailsEdit.self) }

    var details: String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        guard let data = try? encoder.encode(values) else { return "" }
        return String(decoding: data, as: UTF8.self)
    }
}
