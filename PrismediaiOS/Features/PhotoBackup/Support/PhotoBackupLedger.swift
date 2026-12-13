import Foundation

/// The parts already on the server.
struct PhotoBackupLedger: Equatable, Sendable {
    private var modifiedAtByPart: [PhotoBackupPart: [String: Date?]] = [:]

    init(_ entries: [PhotoBackupLedgerEntry] = []) {
        entries.forEach { insert($0) }
    }

    mutating func insert(_ entry: PhotoBackupLedgerEntry) {
        modifiedAtByPart[entry.part, default: [:]].updateValue(entry.modifiedAt, forKey: entry.asset)
    }

    func contains(_ asset: String, part: PhotoBackupPart) -> Bool {
        modifiedAtByPart[part]?[asset] != nil
    }

    func contains(_ asset: String, part: PhotoBackupPart, modifiedAt: Date?) -> Bool {
        guard let recorded = modifiedAtByPart[part]?[asset] else { return false }
        return recorded == modifiedAt
    }
}
