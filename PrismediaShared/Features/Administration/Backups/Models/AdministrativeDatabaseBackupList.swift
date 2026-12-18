import Foundation

public struct AdministrativeDatabaseBackupList: Decodable, Hashable, Sendable {
    public let backups: [AdministrativeDatabaseBackup]
    public let nextAutomaticBackupAt: Date?
    public let backupDirectory: String
    public let automaticRetentionDays: Int
    public let restoreConfirmationText: String

    public init(
        backups: [AdministrativeDatabaseBackup],
        nextAutomaticBackupAt: Date?,
        backupDirectory: String,
        automaticRetentionDays: Int,
        restoreConfirmationText: String
    ) {
        self.backups = backups
        self.nextAutomaticBackupAt = nextAutomaticBackupAt
        self.backupDirectory = backupDirectory
        self.automaticRetentionDays = automaticRetentionDays
        self.restoreConfirmationText = restoreConfirmationText
    }
}

extension AdministrativeDatabaseBackupList {
    private enum CodingKeys: String, CodingKey {
        case backups, nextAutomaticBackupAt, backupDirectory, automaticRetentionDays, restoreConfirmationText
    }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        backups = try fields.decode([AdministrativeDatabaseBackup].self, forKey: .backups)
        nextAutomaticBackupAt = try fields.decodeIfPresent(Date.self, forKey: .nextAutomaticBackupAt)
        backupDirectory = try fields.decode(String.self, forKey: .backupDirectory)
        automaticRetentionDays = try PrismediaDecoding.integer(from: fields, forKey: .automaticRetentionDays)
        restoreConfirmationText = try fields.decode(String.self, forKey: .restoreConfirmationText)
    }
}
