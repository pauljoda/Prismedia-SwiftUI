import Foundation

public struct AdministrativeFileRoot: Codable, Identifiable, Hashable, Sendable {
    public let id: UUID
    public let label: String
    public let path: String
    public let enabled: Bool
    private var isReadOnlyFlag: Bool?
    public var isReadOnly: Bool { isReadOnlyFlag == true }

    enum CodingKeys: String, CodingKey {
        case id, label, path, enabled
        case isReadOnlyFlag = "isReadOnly"
    }

    init(id: UUID, label: String, path: String, enabled: Bool, isReadOnly: Bool = false) {
        self.id = id
        self.label = label
        self.path = path
        self.enabled = enabled
        self.isReadOnlyFlag = isReadOnly
    }
}
