import Foundation

/// Keeps each account's backup choices on this device.
struct PhotoBackupConfigurationStore {
    private static let keyPrefix = "prismedia.photo-backup.configuration.v1."

    /// `nil` keeps nothing, for previews and tests.
    let defaults: UserDefaults?

    func load(for account: PhotoBackupAccount) -> PhotoBackupConfiguration? {
        defaults?.data(forKey: key(account)).flatMap {
            try? JSONDecoder().decode(PhotoBackupConfiguration.self, from: $0)
        }
    }

    func save(_ configuration: PhotoBackupConfiguration?, for account: PhotoBackupAccount) {
        defaults?.set(configuration.flatMap { try? JSONEncoder().encode($0) }, forKey: key(account))
    }

    private static let dismissalPrefix = "prismedia.photo-backup.dismissed.v1."

    func dismissedSetup(for account: PhotoBackupAccount) -> Bool {
        defaults?.bool(forKey: Self.dismissalPrefix + account.storageKey) ?? false
    }

    func dismissSetup(for account: PhotoBackupAccount) {
        defaults?.set(true, forKey: Self.dismissalPrefix + account.storageKey)
    }

    private func key(_ account: PhotoBackupAccount) -> String { Self.keyPrefix + account.storageKey }
}
