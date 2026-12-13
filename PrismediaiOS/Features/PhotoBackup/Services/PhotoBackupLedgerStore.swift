import CryptoKit
import Foundation

/// Remembers on disk what each backup folder already holds, so a run never has to download iCloud
/// originals again just to compare them with the server.
///
/// Entries are appended one line at a time: a large library would otherwise rewrite megabytes for every
/// photo, and an interrupted write can only lose the last line.
actor PhotoBackupLedgerStore {
    private let directory: URL

    init(directory: URL) {
        self.directory = directory
    }

    func load(for destination: PhotoBackupDestination, account: PhotoBackupAccount) -> PhotoBackupLedger {
        guard let data = try? Data(contentsOf: file(destination, account)) else { return PhotoBackupLedger() }
        let decoder = JSONDecoder()
        return PhotoBackupLedger(
            data.split(separator: UInt8(ascii: "\n")).compactMap {
                try? decoder.decode(PhotoBackupLedgerEntry.self, from: Data($0))
            })
    }

    func append(
        _ entry: PhotoBackupLedgerEntry,
        for destination: PhotoBackupDestination,
        account: PhotoBackupAccount
    ) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = file(destination, account)
        if !FileManager.default.fileExists(atPath: url.path) {
            // Background runs happen while the device is locked.
            try Data().write(to: url, options: .completeFileProtectionUntilFirstUserAuthentication)
        }
        let handle = try FileHandle(forWritingTo: url)
        defer { try? handle.close() }
        // The leading line break closes a line that an interrupted write left unfinished.
        let line = Data([UInt8(ascii: "\n")]) + (try JSONEncoder().encode(entry))
        try handle.seekToEnd()
        try handle.write(contentsOf: line)
    }

    /// Forgets a folder that has just been created and is therefore empty.
    func reset(for destination: PhotoBackupDestination, account: PhotoBackupAccount) {
        try? FileManager.default.removeItem(at: file(destination, account))
    }

    private func file(_ destination: PhotoBackupDestination, _ account: PhotoBackupAccount) -> URL {
        let identity = [
            account.storageKey, destination.library.id.uuidString.lowercased(), destination.folder.path,
        ].joined(separator: "|")
        let name = SHA256.hash(data: Data(identity.utf8)).map { String(format: "%02x", $0) }.joined()
        return directory.appending(path: "\(name).jsonl")
    }
}
