import Foundation

public struct AdministrativeDatabaseBackup: Decodable, Identifiable, Hashable, Sendable {
    public let id: UUID
    public let fileName: String
    public let backupPath: String
    public let status: String
    public let isManual: Bool
    public let sizeBytes: Int64?
    public let createdAt: Date
    public let completedAt: Date?
    public let expiresAt: Date?
    public let error: String?

    /// Only a completed server backup can be selected for database restoration.
    public var isRestorable: Bool { status == PrismediaContractCodes.DatabaseBackupStatus.completed }

    public init(
        id: UUID,
        fileName: String,
        backupPath: String,
        status: String,
        isManual: Bool,
        sizeBytes: Int64?,
        createdAt: Date,
        completedAt: Date?,
        expiresAt: Date?,
        error: String?
    ) {
        self.id = id
        self.fileName = fileName
        self.backupPath = backupPath
        self.status = status
        self.isManual = isManual
        self.sizeBytes = sizeBytes
        self.createdAt = createdAt
        self.completedAt = completedAt
        self.expiresAt = expiresAt
        self.error = error
    }
}

extension AdministrativeDatabaseBackup {
    private enum CodingKeys: String, CodingKey {
        case id, fileName, backupPath, status, isManual, sizeBytes, createdAt, completedAt, expiresAt, error
    }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        id = try fields.decode(UUID.self, forKey: .id)
        fileName = try fields.decode(String.self, forKey: .fileName)
        backupPath = try fields.decode(String.self, forKey: .backupPath)
        status = try fields.decode(String.self, forKey: .status)
        isManual = try fields.decode(Bool.self, forKey: .isManual)
        sizeBytes = try PrismediaDecoding.optionalInteger64(from: fields, forKey: .sizeBytes)
        createdAt = try fields.decode(Date.self, forKey: .createdAt)
        completedAt = try fields.decodeIfPresent(Date.self, forKey: .completedAt)
        expiresAt = try fields.decodeIfPresent(Date.self, forKey: .expiresAt)
        error = try fields.decodeIfPresent(String.self, forKey: .error)
    }
}
